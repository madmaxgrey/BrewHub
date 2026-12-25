<div align="center">

<img src="assets/banner.svg" alt="Brew Hub" width="100%" />

A [Millennium](https://steambrew.app) plugin that adds a **Brew Hub** tab to Millennium's settings, next to Plugins. It lists the themes and plugins from [steambrew.app](https://steambrew.app) and installs them using Millennium's own installer. No plugin ID to copy and paste.

<p>
  <img src="https://img.shields.io/github/v/release/madmaxgrey/BrewHub?style=flat&color=b062fd&labelColor=14101f" />
  <img src="https://img.shields.io/github/stars/madmaxgrey/BrewHub?style=flat&color=b062fd&labelColor=14101f" />
  <img src="https://img.shields.io/github/downloads/madmaxgrey/BrewHub/total?style=flat&color=b062fd&labelColor=14101f" />
  <img src="https://img.shields.io/github/license/madmaxgrey/BrewHub?style=flat&color=b062fd&labelColor=14101f" />
  <img src="https://img.shields.io/badge/Windows%20%7C%20Linux-14101f?style=flat&logo=steam&logoColor=white" />
</p>

[**Features**](#-features) · [**Install**](#-install) · [**Translations**](#-translations) · [**Notes**](#-notes) · [**Build**](#-build)

<br>

![Brew Hub showcase](assets/showcase.webp)

</div>

### ✨ Features

**Browse**
- Two sections, **Themes** and **Plugins**, laid out like steambrew.app: sort pills, a filter (all, installed, not installed, theme tags) and search
- Click a card (or **Details**) for facts, the full README (tables, nested lists, code, images and collapsible sections, as on the site) and links to steambrew.app, GitHub and Discord

**Install**
- **Install** runs Millennium's installer and shows its progress on the card. Installs count towards the download numbers on steambrew.app
- Installed themes offer **Use theme**, with Millennium's own "Restart Required" dialog. Installed plugins offer **Enable**
- Stays in step with Millennium: uninstall in Millennium's own tabs and the card offers **Install** again within seconds, no restart needed
- A Steam notification when an install finishes, on by default. Switch it off in Millennium → Plugins → Brew Hub

**Unofficial section**
- Add a plugin or theme by its GitHub link (or `owner/repo`) and Brew Hub works out which it is
- Plugins install their latest release (`.zip` or `.star`). Themes install from the newest commit and need a `skin.json`
- Brew Hub downloads these itself, because Millennium's installer only accepts steambrew.app. Unpacking a `.zip` or a theme uses `tar` on Windows, and `unzip`, `bsdtar` or `python3` on Linux
- **Update** shows when something newer exists, and updating reloads the Steam UI by itself, so no Steam restart. Checks run when the section opens and on **Refresh**
- Installed plugins that steambrew.app does not list appear below the list, where a GitHub repository can be linked to them
- **Include pre-releases** in Brew Hub's settings also offers pre-release plugin versions
- Entries that later appear on steambrew.app move to Themes or Plugins. Unofficial entries are not reviewed

**Look and feel**
- Square corners like Steam's own UI. SpaceTheme and Minimal Dark colours are picked up, any other theme gets neutral tints
- For theme authors: every `bh-…` class name and CSS variable is listed in Millennium → Plugins → Brew Hub, with click-to-copy selectors and a CSS skeleton
- Works with any theme, on Windows and Linux

### 📦 Install

Grab the `.star` from [**Releases**](https://github.com/madmaxgrey/BrewHub/releases), or build it (see [Build](#-build)), and copy it into Millennium's plugins folder:

| System | Path |
| :-- | :-- |
| Windows | `<Steam>\millennium\plugins\` |
| Linux | `~/.local/share/millennium/plugins/` |

Enable **Brew Hub** under Millennium → Plugins and restart Steam if asked.

### 🌍 Translations

Brew Hub follows Steam's language: German, French, Spanish, Brazilian Portuguese, Russian, Chinese (simplified and traditional), Japanese, Korean and Polish. Everything else shows English. The translations are machine-quality, so corrections are welcome.

<details>
<summary><b>Add or fix a language</b></summary>

<br>

Edit the `LOCALES` block in `frontend/index.tsx`: copy the `english` block, rename it to Steam's name for the language (for example `italian`) and translate the values, keeping `{0}` where it is. Missing keys fall back to English.

</details>

### 📝 Notes

> [!IMPORTANT]
> Millennium has no way to add settings tabs, so Brew Hub patches Millennium's settings page and calls its internal installer functions. A Millennium update can change either. If the tab is missing, run `__brewhub.diagnose()` in the SharedJSContext console (steps under Console helpers below) and include the result in your bug report.

- Needs Millennium 3.6.2 or newer
- The lists come from steambrew.app, fetched by the plugin's backend because Steam's UI cannot read them directly (no CORS header). The site sometimes times out, and **Refresh** tries again
- READMEs are drawn as plain elements, never raw HTML
- Plugins whose latest build fails on steambrew.app cannot be installed, same as in Millennium's own installer

<details>
<summary><b>🧰 Console helpers</b></summary>

<br>

These run in the **SharedJSContext** console, which needs Steam in dev mode:

1. Fully close Steam, then start it with the `-dev` flag. On Windows, this PowerShell command does it for you:

   ```powershell
   & "$((gp 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam').InstallPath)\steam.exe" -dev
   ```

   Otherwise start Steam yourself with the `-dev` flag (for example `steam -dev`).
2. In your browser, open `http://localhost:8080`.
3. Click **SharedJSContext** and open its **Console** tab.
4. Paste a command below and press Enter.

| Command | What it does |
| :-- | :-- |
| `__brewhub.status()` | Shows the plugin's current state |
| `__brewhub.diagnose()` | Diagnostic output for bug reports |
| `__brewhub.reload()` | Reloads Brew Hub |
| `__brewhub.install('theme', '<id>')` | Installs a theme by ID |
| `__brewhub.install('plugin', '<id>')` | Installs a plugin by ID |

</details>

### 🔨 Build

Needs [Bun](https://bun.sh) 1.4.3 or newer.

```
bun install
bun run build
```

### 📄 License

MIT, see [LICENSE](LICENSE).

<div align="center">

<img src="assets/footer.svg" alt="" width="100%" />

</div>
