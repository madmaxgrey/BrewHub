# Brew Hub

A Millennium plugin that adds a **Brew Hub** tab to Millennium's settings, next to Plugins. It lists the themes and plugins from [steambrew.app](https://steambrew.app) and installs them with one click, using Millennium's own installer. No plugin ID to copy and paste.

![Brew Hub showcase](assets/showcase.webp)

- Two sections, **Themes** and **Plugins**, laid out like steambrew.app: sort pills, a filter (all, installed, not installed, theme tags) and search
- Click a card (or **Details**) for facts, the full README (tables, nested lists, code, images and collapsible sections, as on the site) and links to steambrew.app, GitHub and Discord
- **Install** runs Millennium's installer and shows its progress on the card; installs count towards the download numbers on steambrew.app
- Installed themes offer **Use theme**, with Millennium's own "Restart Required" dialog; installed plugins offer **Enable**
- Stays in step with Millennium: uninstall in Millennium's own tabs and the card offers **Install** again within seconds, no restart needed
- **Unofficial** section: add a plugin or theme by its GitHub link (or `owner/repo`) and Brew Hub works out which it is. Plugins install their latest release (`.zip` or `.star`); themes install from the newest commit and need a `skin.json`. **Update** shows when something newer exists, and updating reloads the Steam UI by itself, so no Steam restart. Checks run when the section opens and on **Refresh**. Installed plugins that steambrew.app does not list appear below the list, where a GitHub repository can be linked to them. **Include pre-releases** in Brew Hub's settings also offers pre-release plugin versions. Entries that later appear on steambrew.app move to Themes or Plugins. Unofficial entries are not reviewed
- A Steam notification when an install finishes, on by default; switch it off in Millennium → Plugins → Brew Hub
- Square corners like Steam's own UI; SpaceTheme and Minimal Dark colours are picked up, any other theme gets neutral tints
- For theme authors: every `bh-…` class name and CSS variable is listed in Millennium → Plugins → Brew Hub, with click-to-copy selectors and a CSS skeleton
- Works with any theme, on Windows and Linux

## Install

Grab the `.star` from Releases, or build it (below), and copy it into Millennium's plugins folder: `<Steam>\millennium\plugins\` on Windows, `~/.local/share/millennium/plugins/` on Linux. Enable **Brew Hub** under Millennium → Plugins and restart Steam if asked.

## Translations

Brew Hub follows Steam's language: German, French, Spanish, Brazilian Portuguese, Russian, Chinese (simplified and traditional), Japanese, Korean and Polish; everything else shows English. The translations are machine-quality, so corrections are welcome.

To add or fix a language, edit the `LOCALES` block in `frontend/index.tsx`: copy the `english` block, rename it to Steam's name for the language (for example `italian`) and translate the values, keeping `{0}` where it is. Missing keys fall back to English.

## Notes

> [!IMPORTANT]
> Millennium has no way to add settings tabs, so Brew Hub patches Millennium's settings page and calls its internal installer functions. A Millennium update can change either. If the tab is missing, run `__brewhub.diagnose()` in the Steam UI console and include the result in your bug report.

- Needs Millennium 3.6.2 or newer.
- The lists come from steambrew.app, fetched by the plugin's backend because Steam's UI cannot read them directly (no CORS header). The site sometimes times out; **Refresh** tries again.
- READMEs are drawn as plain elements, never raw HTML.
- Plugins whose latest build fails on steambrew.app cannot be installed, same as in Millennium's own installer.
- Console helpers: `__brewhub.status()`, `__brewhub.diagnose()`, `__brewhub.reload()`, `__brewhub.install('theme', '<id>')` or `('plugin', '<id>')`.

## Build

Needs [Bun](https://bun.sh) 1.4.3 or newer.

```
bun install
bun run build
```

## License

MIT, see [LICENSE](LICENSE).
