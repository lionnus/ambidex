import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';

export default class AmbidexExtension extends Extension {
    enable() {
        this._settings = new Gio.Settings({schema_id: 'org.gnome.desktop.peripherals.mouse'});
        this._button = new PanelMenu.Button(0.0, 'Ambidex', true);
        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        const label = new St.Label({y_align: Clutter.ActorAlign.CENTER});
        box.add_child(new St.Icon({icon_name: 'input-mouse-symbolic', style_class: 'system-status-icon'}));
        box.add_child(label);
        this._button.add_child(box);

        const update = () => {
            label.text = this._settings.get_boolean('left-handed') ? 'L' : 'R';
        };
        this._settings.connectObject('changed::left-handed', update, this._button);
        update();

        // Switch on release: X refuses to remap a button that is held down.
        this._button.connect('button-release-event', () => {
            this._settings.set_boolean('left-handed', !this._settings.get_boolean('left-handed'));
            return Clutter.EVENT_STOP;
        });
        Main.panel.addToStatusArea('ambidex', this._button);
    }

    disable() {
        this._button.destroy();
        this._button = null;
        this._settings = null;
    }
}
