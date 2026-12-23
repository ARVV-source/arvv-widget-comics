// SPDX-License-Identifier: GPL-3.0-or-later
// Adds the widget to the main desktop. If it is already there, it does not move it.
var d = desktops()[0];
if (d.widgets("terreverte.widget.comics").length > 0) {
    print("already there");
} else {
    var right = screenGeometry(d.screen).width - 48 - 296; // 48 px from the right edge
    d.addWidget("terreverte.widget.comics", right, 366, 296, 400); // x, y, width, height
    print("added");
}
