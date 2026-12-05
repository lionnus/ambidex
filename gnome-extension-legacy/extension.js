const { Clutter, Gio, St } = imports.gi;
const Main = imports.ui.main;
const PanelMenu = imports.ui.panelMenu;

let button, settings, changedId;

function init() {}

function enable() {
    settings = new Gio.Settings({ schema_id: 'org.gnome.desktop.peripherals.mouse' });
    button = new PanelMenu.Button(0.0, 'Ambidex', true);
    let box = new St.BoxLayout({ style_class: 'panel-status-menu-box' });
    let label = new St.Label({ y_align: Clutter.ActorAlign.CENTER });
    box.add_child(new St.Icon({ icon_name: 'input-mouse-symbolic', style_class: 'system-status-icon' }));
    box.add_child(label);
    button.add_child(box);

    let update = () => { label.text = settings.get_boolean('left-handed') ? 'L' : 'R'; };
    changedId = settings.connect('changed::left-handed', update);
    update();

    // Switch on release: X refuses to remap a button that is held down.
    button.connect('button-release-event', () => {
        settings.set_boolean('left-handed', !settings.get_boolean('left-handed'));
        return Clutter.EVENT_STOP;
    });
    Main.panel.addToStatusArea('ambidex', button);
}

function disable() {
    settings.disconnect(changedId);
    button.destroy();
    button = settings = null;
}
