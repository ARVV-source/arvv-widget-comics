// SPDX-License-Identifier: GPL-3.0-or-later
// Adds the widget to the main desktop. If it is already there, it does not move it.
var d = desktops()[0];
if (d.widgets("arvv.widget.comics").length > 0) {
    print("already there");
} else {
    d.addWidget("arvv.widget.comics", 1184, 366, 296, 400); // x, y, width, height
    print("added");
}
