# Terreverte Comics Widget

A random comic panel every 30 minutes on the KDE Plasma 6 desktop.

- **Click:** see it big, in the middle of the screen, to read the small text. Click it, click outside or press Esc to close.
- **Your own folder:** right click → Configure → choose a folder. Then it shows only those images, at random, and downloads nothing. Images you add later show up by themselves. Clear the folder to go back to comics from the internet.
- **Button that shows on hover:** another panel. **Double click:** open the original post in the browser.
- The card takes the shape of each image.
- **On hover:** the post title.
- It pauses when a maximized window covers the desktop.

## Where they come from

From public [Lemmy](https://join-lemmy.org) communities, through their API:

- [Peanuts](https://discuss.online/c/peanuts): only the original Charles Schulz strips, which are posted daily with the date as the title
- [Comic Strips](https://lemmy.world/c/comicstrips): only the best voted of the month

This project includes no images; they belong to their authors. People post them: posts marked as adult content are skipped, but there may be innuendo.
When each image is fetched, the server that hosts it sees your IP, the same as when you open it in a browser.

To change the communities or how often it changes, edit the top of `package/contents/ui/main.qml`.

## Usage

    ./install.sh      # install, or update if you changed something
    ./uninstall.sh    # remove it

The interface is in English, with a Spanish translation. To add a language, copy `po/es.po` to `po/<code>.po` and translate it.

To move it or resize it: right-click the desktop → Enter Edit Mode.

License: GPL-3.0-or-later
