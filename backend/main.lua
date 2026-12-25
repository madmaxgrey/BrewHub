local logger     = require("logger")
local millennium = require("millennium")
local json       = require("json")
local http_ok, http = pcall(require, "http")
local fs_ok, fs = pcall(require, "fs")
local utils_ok, utils = pcall(require, "utils")

-- Steam's UI cannot read steambrew.app's list endpoints (no CORS header), so the backend fetches them.
local SITE = "https://steambrew.app"

local function clean(v)
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" or t == "table" then return v end
    return nil -- nil and json null
end

local function fail(msg)
    return json.encode({ __error = msg })
end

-- owner and repository names as GitHub allows them; they end up in commands and paths, so nothing else gets through
local function valid_name(v) return type(v) == "string" and v:match("^[%w%-%._]+$") ~= nil and not v:match("^%.+$") end

local function fetch(path)
    if not http_ok or type(http) ~= "table" or type(http.get) ~= "function" then
        return nil, "the http module is not available"
    end
    local ok, res, err = pcall(http.get, SITE .. path, { headers = { ["Accept"] = "application/json" }, timeout = 25 })
    if not ok then return nil, tostring(res) end
    if type(res) ~= "table" then return nil, tostring(err or "no answer") end
    if res.status ~= 200 then return nil, "HTTP " .. tostring(res.status) end
    if type(res.body) ~= "string" then return nil, "empty answer" end
    return res.body
end

local function slim_theme(t)
    local d  = type(t.data) == "table" and t.data or {}
    local sd = type(t.skin_data) == "table" and t.skin_data or {}
    local dg = type(d.github) == "table" and d.github or {}
    local g  = type(sd.github) == "table" and sd.github or {}
    local cd = type(t.commit_data) == "table" and t.commit_data or {}
    return {
        id = clean(d.id), name = clean(t.name), description = clean(t.description) or clean(sd.description),
        version = clean(t.version), tags = clean(t.tags), header_image = clean(t.header_image),
        author = clean(sd.author), owner = clean(g.owner) or clean(dg.owner), repo = clean(g.repo_name) or clean(dg.repo),
        downloads = clean(d.download), committed = clean(cd.committedDate), splash_image = clean(t.splash_image),
        discord = type(sd.discord_support) == "table" and clean(sd.discord_support.inviteCodeExcludingLink) or nil,
    }
end

local function slim_plugin(p)
    local pj = type(p.pluginJson) == "table" and p.pluginJson or {}
    return {
        id = clean(p.id), name = clean(pj.name), common_name = clean(pj.common_name), description = clean(pj.description),
        version = clean(pj.version), author = clean(p.repoOwner) or clean(pj.author), downloads = clean(p.downloadCount),
        size = clean(p.downloadSize), committed = clean(p.commitDate), unlisted = clean(p.unlisted),
        hasValidBuild = clean(p.hasValidBuild), stars = clean(p.stargazerCount), disk = clean(p.diskUsage),
        backend = clean(pj.backendType), repo_owner = clean(p.repoOwner), repo_name = clean(p.repoName),
        change = type(p.commitMessage) == "string" and p.commitMessage:match("^[^\r\n]*"):sub(1, 200) or nil,
    }
end

-- the list endpoints carry readmes and theme settings: keep only what the cards show
---@ffi
---@param kind string
---@return string
function bh_list(kind)
    local path, slim
    if kind == "themes" then path, slim = "/api/v2", slim_theme
    elseif kind == "plugins" then path, slim = "/api/v1/plugins", slim_plugin
    else return fail("unknown list") end

    local body, err = fetch(path)
    if not body then return fail(err) end
    local ok, list = pcall(json.decode, body)
    if not ok or type(list) ~= "table" then return fail("unexpected answer from steambrew.app") end

    local out = {}
    for _, item in ipairs(list) do
        if type(item) == "table" then out[#out + 1] = slim(item) end
    end
    local enc_ok, text = pcall(json.encode, out)
    if not enc_ok then return fail("could not read the list") end
    return text
end

-- single answers from steambrew.app (plugin details, download counter); paths are limited to its API
---@ffi
---@param path string
---@return string
function bh_get(path)
    if type(path) ~= "string" or not path:match("^/api/[%w%-%._~/%?&=]*$") then return fail("bad path") end
    local body, err = fetch(path)
    if not body then return fail(err) end
    return body
end

-- a README from GitHub, for the details view (themes have none on steambrew.app)
---@ffi
---@param owner string
---@param repo string
---@return string
function bh_readme(owner, repo)
    if type(owner) ~= "string" or type(repo) ~= "string" or not owner:match("^[%w%-%._]+$") or not repo:match("^[%w%-%._]+$") then
        return fail("bad repository")
    end
    if not http_ok or type(http) ~= "table" or type(http.get) ~= "function" then return fail("the http module is not available") end
    for _, name in ipairs({ "README.md", "readme.md", "Readme.md", "README.markdown", "README" }) do
        local ok, res = pcall(http.get, "https://raw.githubusercontent.com/" .. owner .. "/" .. repo .. "/HEAD/" .. name, { timeout = 15 })
        if ok and type(res) == "table" and res.status == 200 and type(res.body) == "string" and #res.body > 0 then
            return json.encode({ text = res.body:sub(1, 120000) })
        end
    end
    return fail("no README found")
end

-- the latest release of a GitHub repository, for the Unofficial tab: only the tag and the .zip/.star-style files
-- pre: also accept a release marked as pre-release (the newest non-draft one)
---@ffi
---@param owner string
---@param repo string
---@param pre boolean
---@return string
function bh_release(owner, repo, pre)
    if not valid_name(owner) or not valid_name(repo) then return fail("bad repository") end
    if not http_ok or type(http) ~= "table" or type(http.get) ~= "function" then return fail("the http module is not available") end
    local url = "https://api.github.com/repos/" .. owner .. "/" .. repo .. (pre and "/releases?per_page=15" or "/releases/latest")
    local ok, res = pcall(http.get, url, {
        headers = { ["Accept"] = "application/vnd.github+json", ["User-Agent"] = "Brew-Hub" }, timeout = 20,
    })
    if not ok then return fail(tostring(res)) end
    if type(res) ~= "table" then return fail("no answer from GitHub") end
    if res.status == 404 then return fail("no release found") end
    if res.status == 403 or res.status == 429 then return fail("GitHub is limiting requests, try again later") end
    if res.status ~= 200 then return fail("HTTP " .. tostring(res.status)) end
    local dok, rel = pcall(json.decode, res.body)
    if dok and pre and type(rel) == "table" then
        local pick
        for _, r in ipairs(rel) do
            if type(r) == "table" and r.draft ~= true and type(r.tag_name) == "string" then pick = r break end
        end
        rel = pick
    end
    if not dok or type(rel) ~= "table" or type(rel.tag_name) ~= "string" then return fail(pre and "no release found" or "unexpected answer from GitHub") end
    local assets = {}
    if type(rel.assets) == "table" then
        for _, a in ipairs(rel.assets) do
            if type(a) == "table" and type(a.name) == "string" and type(a.browser_download_url) == "string" then
                assets[#assets + 1] = { name = a.name, url = a.browser_download_url, size = type(a.size) == "number" and a.size or 0 }
            end
        end
    end
    return json.encode({ tag = rel.tag_name, name = clean(rel.name), published = clean(rel.published_at), prerelease = rel.prerelease == true, assets = assets })
end

-- is a repository a Steam theme (skin.json at the top) or a plugin (it has releases, or a plugin.json)? Used by the add box so nobody has to say which
---@ffi
---@param owner string
---@param repo string
---@return string
function bh_kind(owner, repo)
    if not valid_name(owner) or not valid_name(repo) then return fail("bad repository") end
    if not http_ok or type(http) ~= "table" or type(http.get) ~= "function" then return fail("the http module is not available") end
    local base = "https://api.github.com/repos/" .. owner .. "/" .. repo
    -- returns the HTTP status and body, or nil, message
    local function get(path)
        local ok, res = pcall(http.get, base .. path, { headers = { ["Accept"] = "application/vnd.github+json", ["User-Agent"] = "Brew-Hub" }, timeout = 20 })
        if not ok then return nil, tostring(res) end
        if type(res) ~= "table" then return nil, "no answer from GitHub" end
        return res.status, res.body
    end
    local function limited(st) return st == 403 or st == 429 end
    local st, body = get("/contents/skin.json")
    if not st then return fail(body) end
    if limited(st) then return fail("GitHub is limiting requests, try again later") end
    if st == 200 then return json.encode({ kind = "theme" }) end
    if st ~= 404 then return fail("HTTP " .. tostring(st)) end
    st, body = get("/releases?per_page=1")
    if not st then return fail(body) end
    if limited(st) then return fail("GitHub is limiting requests, try again later") end
    if st == 200 then
        local ok, list = pcall(json.decode, body)
        if ok and type(list) == "table" and #list > 0 then return json.encode({ kind = "plugin" }) end
    end
    st, body = get("/contents/plugin.json")
    if not st then return fail(body) end
    if limited(st) then return fail("GitHub is limiting requests, try again later") end
    if st == 200 then return json.encode({ kind = "plugin" }) end
    return fail("not found, or it is neither a theme (skin.json) nor a plugin with a release")
end

-- the newest commit of a repository (default branch), for unofficial themes that install from source
---@ffi
---@param owner string
---@param repo string
---@return string
function bh_commit(owner, repo)
    if not valid_name(owner) or not valid_name(repo) then return fail("bad repository") end
    if not http_ok or type(http) ~= "table" or type(http.get) ~= "function" then return fail("the http module is not available") end
    local ok, res = pcall(http.get, "https://api.github.com/repos/" .. owner .. "/" .. repo .. "/commits/HEAD", {
        headers = { ["Accept"] = "application/vnd.github+json", ["User-Agent"] = "Brew-Hub" }, timeout = 20,
    })
    if not ok then return fail(tostring(res)) end
    if type(res) ~= "table" then return fail("no answer from GitHub") end
    if res.status == 404 or res.status == 409 then return fail("repository not found or empty") end
    if res.status == 403 or res.status == 429 then return fail("GitHub is limiting requests, try again later") end
    if res.status ~= 200 then return fail("HTTP " .. tostring(res.status)) end
    local dok, c = pcall(json.decode, res.body)
    if not dok or type(c) ~= "table" or type(c.sha) ~= "string" or not c.sha:match("^%x+$") then return fail("unexpected answer from GitHub") end
    local cm = type(c.commit) == "table" and c.commit or {}
    local who = type(cm.committer) == "table" and cm.committer or {}
    return json.encode({
        sha = c.sha:lower(), date = clean(who.date),
        message = type(cm.message) == "string" and cm.message:match("^[^\r\n]*"):sub(1, 200) or nil,
    })
end

-- Millennium's themes folder sits next to its plugins folder
local function themes_dir(plugins_path)
    if not fs_ok or type(fs) ~= "table" then return nil, "the fs module is not available" end
    if type(plugins_path) ~= "string" or plugins_path == "" or plugins_path:find("..", 1, true) then return nil, "bad plugins path" end
    if not fs.is_directory(plugins_path) then return nil, "plugins folder not found" end
    local dir = fs.join(fs.parent_path(plugins_path), "themes")
    if not fs.is_directory(dir) then return nil, "themes folder not found" end
    return dir
end

-- commit recorded by Millennium (metadata.json) for an installed theme folder
---@ffi
---@param plugins_path string
---@param folder string
---@return string
function bh_theme_meta(plugins_path, folder)
    if not valid_name(folder) then return fail("bad folder") end
    local dir, err = themes_dir(plugins_path)
    if not dir then return fail(err) end
    if not utils_ok or type(utils) ~= "table" then return fail("the utils module is not available") end
    local text = utils.read_file(fs.join(dir, folder, "metadata.json"))
    if type(text) ~= "string" then return fail("no metadata") end
    local ok, m = pcall(json.decode, text)
    if not ok or type(m) ~= "table" or type(m.commit) ~= "string" then return fail("no metadata") end
    return json.encode({ commit = m.commit:lower() })
end

-- Millennium's own installer only downloads from steambrew.app, so GitHub downloads are done here

local function paths_ok(plugins_path)
    if not fs_ok or type(fs) ~= "table" then return nil, "the fs module is not available" end
    if not http_ok or type(http) ~= "table" or type(http.download) ~= "function" then return nil, "this Millennium cannot download files" end
    if type(plugins_path) ~= "string" or plugins_path == "" or plugins_path:find("..", 1, true) then return nil, "bad plugins path" end
    if not fs.is_directory(plugins_path) then return nil, "plugins folder not found" end
    return true
end

-- a plain .star file name, no folders
local function valid_star(v) return type(v) == "string" and v:match('^[^/\\:%*%?"<>|]+%.star$') ~= nil and v:sub(1, 1) ~= "." end

local function release_url(v) return type(v) == "string" and v:match("^https://github%.com/[%w%-%._]+/[%w%-%._]+/releases/download/[^%s\"]+$") ~= nil end

local function download(url, dest)
    local ok, res, err = pcall(http.download, url, dest, { timeout = 180, user_agent = "Brew-Hub" })
    if ok and type(res) == "table" and res.status == 200 and (res.bytes_written or 0) > 0 then return true end
    fs.remove(dest)
    if not ok then return nil, tostring(res) end
    if type(res) == "table" then return nil, "download failed (HTTP " .. tostring(res.status) .. ")" end
    return nil, "download failed: " .. tostring(err)
end

-- unzips with the system's own tools: tar ships with Windows 10 and later
local function extract(zip, dir)
    if not utils_ok or type(utils) ~= "table" or type(utils.exec) ~= "function" then return nil, "the utils module is not available" end
    for _, p in ipairs({ zip, dir }) do
        if p:find('["`$%%\r\n]') then return nil, "the Millennium folder path has characters that cannot be used" end
    end
    local cmds
    if package.config:sub(1, 1) == "\\" then
        cmds = { '%SystemRoot%\\System32\\tar.exe -xf "' .. zip .. '" -C "' .. dir .. '"' }
    else
        local env = "env -u LD_LIBRARY_PATH -u LD_PRELOAD "
        cmds = {
            env .. 'unzip -oq "' .. zip .. '" -d "' .. dir .. '"',
            env .. 'bsdtar -xf "' .. zip .. '" -C "' .. dir .. '"',
            env .. 'python3 -m zipfile -e "' .. zip .. '" "' .. dir .. '"',
        }
    end
    for _, cmd in ipairs(cmds) do
        local ok, _, code = pcall(utils.exec, cmd)
        if ok and code == 0 then return true end
    end
    return nil, "could not extract the archive"
end

-- downloads a zip into a scratch folder beside the plugins folder; returns the scratch folder and the unzipped folder
local function fetch_zip(plugins_path, url)
    local tmp = fs.join(fs.parent_path(plugins_path), "brewhub-tmp")
    local out = fs.join(tmp, "files")
    fs.remove_all(tmp)
    fs.create_directories(out)
    local zip = fs.join(tmp, "download.zip")
    local ok, err = download(url, zip)
    if ok then ok, err = extract(zip, out) end
    if not ok then
        fs.remove_all(tmp)
        return nil, err
    end
    return tmp, out
end

-- a .star release goes straight into the plugins folder; the old file is kept as .bak until Millennium has read the new one
---@ffi
---@param plugins_path string
---@param url string
---@param name string
---@param replace boolean
---@return string
function bh_star_install(plugins_path, url, name, replace)
    local ok, err = paths_ok(plugins_path)
    if not ok then return fail(err) end
    if not release_url(url) or not valid_star(name) then return fail("bad download") end
    local dest = fs.join(plugins_path, name)
    local part, bak = dest .. ".part", dest .. ".bak"
    local exists = fs.is_file(dest)
    if exists and not replace then return fail("a file named " .. name .. " is already in the plugins folder") end
    ok, err = download(url, part)
    if not ok then return fail(err) end
    fs.remove(bak)
    if exists and not fs.rename(dest, bak) then
        fs.remove(part)
        return fail("could not replace " .. name)
    end
    if not fs.rename(part, dest) then
        if exists then fs.rename(bak, dest) end
        fs.remove(part)
        return fail("could not save " .. name)
    end
    return json.encode({ ok = true })
end

-- keep = the new file is good: drop the backup. Otherwise put the old one back
---@ffi
---@param plugins_path string
---@param name string
---@param keep boolean
---@return string
function bh_star_finish(plugins_path, name, keep)
    local ok, err = paths_ok(plugins_path)
    if not ok then return fail(err) end
    if not valid_star(name) then return fail("bad file name") end
    local dest = fs.join(plugins_path, name)
    local bak = dest .. ".bak"
    if keep then
        fs.remove(bak)
    else
        fs.remove(dest)
        if fs.is_file(bak) then fs.rename(bak, dest) end
    end
    return json.encode({ ok = true })
end

-- a .zip release: its plugin folders (and .star files) are copied into the plugins folder
---@ffi
---@param plugins_path string
---@param url string
---@return string
function bh_zip_install(plugins_path, url)
    local ok, err = paths_ok(plugins_path)
    if not ok then return fail(err) end
    if not release_url(url) then return fail("bad download") end
    local tmp, out = fetch_zip(plugins_path, url)
    if not tmp then return fail(out) end
    local found, problem = 0, nil
    for _, e in ipairs(fs.list(out) or {}) do
        local copied, cerr = true, nil
        if e.is_directory and fs.is_file(fs.join(e.path, "plugin.json")) then
            local dest = fs.join(plugins_path, e.name)
            fs.create_directories(dest)
            copied, cerr = fs.copy_recursive(e.path, dest)
            found = found + 1
        elseif e.is_file and valid_star(e.name) then
            copied, cerr = fs.copy_recursive(e.path, fs.join(plugins_path, e.name))
            found = found + 1
        end
        if not copied then problem = tostring(cerr) end
    end
    fs.remove_all(tmp)
    if problem then return fail("could not copy the plugin: " .. problem) end
    if found == 0 then return fail("the release holds no plugin") end
    return json.encode({ ok = true })
end

-- a theme is the repository's source at one commit
---@ffi
---@param plugins_path string
---@param owner string
---@param repo string
---@param sha string
---@return string
function bh_theme_install(plugins_path, owner, repo, sha)
    if not valid_name(owner) or not valid_name(repo) then return fail("bad repository") end
    if type(sha) ~= "string" or not sha:match("^%x+$") or #sha < 7 or #sha > 64 then return fail("bad commit") end
    local ok, err = paths_ok(plugins_path)
    if not ok then return fail(err) end
    local dir
    dir, err = themes_dir(plugins_path)
    if not dir then return fail(err) end
    local tmp, out = fetch_zip(plugins_path, "https://codeload.github.com/" .. owner .. "/" .. repo .. "/zip/" .. sha)
    if not tmp then return fail(out) end
    -- GitHub wraps everything in one <repo>-<commit> folder
    local src
    for _, e in ipairs(fs.list(out) or {}) do
        if e.is_directory then src = e.path break end
    end
    if not src or not fs.is_file(fs.join(src, "skin.json")) then
        fs.remove_all(tmp)
        return fail("not a Steam theme (no skin.json)")
    end
    local dest = fs.join(dir, repo)
    fs.create_directories(dest)
    local copied, cerr = fs.copy_recursive(src, dest)
    fs.remove_all(tmp)
    if not copied then return fail("could not copy the theme: " .. tostring(cerr)) end
    -- same file Millennium writes, so its own update check keeps working
    utils.write_file(fs.join(dest, "metadata.json"), json.encode({ owner = owner, repo = repo, commit = sha:lower() }))
    return json.encode({ ok = true })
end


local function on_load()
    logger:info("Brew Hub loaded")
    millennium.ready()
end

local function on_unload()
    logger:info("Brew Hub unloaded")
end

local function on_frontend_loaded()
    logger:info("Brew Hub frontend loaded")
end

return {
    on_load = on_load,
    on_unload = on_unload,
    on_frontend_loaded = on_frontend_loaded,
}
