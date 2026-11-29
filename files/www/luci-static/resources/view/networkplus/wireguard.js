'use strict';
'require view';
'require rpc';
'require ui';

var callStatus = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'status'
});

var callInitialize = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'initialize',
    params: ['address', 'port']
});

var callClients = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'clients'
});

var callQR = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'qrcode',
    params: ['id']
});

var callDownload = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'download',
    params: ['id']
});

var callCreate = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'create',
    params: ['name']
});

var callRename = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'rename',
    params: ['id', 'name']
});

var callDelete = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'delete',
    params: ['id']
});

var callEnable = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'enable',
    params: ['id']
});

var callDisable = rpc.declare({
    object: 'networkplus-wireguard',
    method: 'disable',
    params: ['id']
});

var HU = {
    "Initialize WireGuard": "WireGuard inicializálása",
    "VPN server address (/24)": "VPN szerver IP-címe (/24)",
    "Use a private IPv4 address ending in .1/24. Choose a network that is not already in use.": "Magánhálózati IPv4-címet adjon meg .1/24 végződéssel. Válasszon még nem használt címtartományt.",
    "UDP listen port": "UDP figyelőport",
    "This creates a new dedicated VPN interface and permits VPN access from WAN to the router and LAN. Existing WireGuard interfaces are not modified.": "Új, elkülönített VPN-interfész jön létre, amely a WAN felől VPN-kapcsolatot engedélyez a routerhez és a LAN-hoz. A meglévő WireGuard interfészek nem módosulnak.",
    "Invalid VPN address": "Érvénytelen VPN-cím",
    "Invalid UDP port": "Érvénytelen UDP-port",
    "Network configuration is busy": "A hálózati konfiguráció foglalt",
    "WireGuard already initialized": "A WireGuard már inicializálva van",
    "NetworkPlus configuration conflict": "Network+ konfigurációs ütközés",
    "LAN or WAN firewall zone conflict": "LAN vagy WAN tűzfalzóna ütközése",
    "VPN network overlaps an existing network": "A VPN-címtartomány átfed egy meglévő hálózattal",
    "VPN port already in use": "A VPN-port már használatban van",
    "Key generation failed": "A kulcsgenerálás sikertelen",
    "Configuration failed": "A konfigurálás sikertelen",
    "Rollback failed; check router configuration": "A visszaállítás sikertelen; ellenőrizze a router konfigurációját",
    "Activation failed": "Az aktiválás sikertelen",
    "Deactivation failed": "A letiltás sikertelen",
    "LAN network not found": "A LAN-hálózat nem található",
    "File creation failed": "A fájl létrehozása sikertelen",
    "File removal failed": "A fájl törlése sikertelen",
    "WireGuard is not initialized": "A WireGuard nincs inicializálva",
    "Invalid client": "Érvénytelen kliens",
    "Initialize WireGuard using the button below.": "Inicializálja a WireGuardot az alábbi gombbal.",
    "Unknown error": "Ismeretlen hiba",
    'Secure remote access to your home network': 'Biztonságos távoli hozzáférés az otthoni hálózathoz',
    'System requirements': 'Rendszerkövetelmények',
    'Requirement': 'Követelmény',
    'Status': 'Állapot',
    'Installed': 'Telepítve',
    'Not installed': 'Nincs telepítve',
    'Configured': 'Beállítva',
    'Not configured': 'Nincs beállítva',
    'Running': 'Működik',
    'Not running': 'Nem működik',
    'WireGuard configuration': 'WireGuard konfiguráció',
    'WireGuard service': 'WireGuard szolgáltatás',
    'DDNS configuration': 'DDNS konfiguráció',
    'DDNS hostname': 'DDNS-név',
    'Interface': 'Interfész',
    'Port': 'Port',
    'VPN address': 'VPN-cím',
    'All requirements satisfied': 'Minden előfeltétel teljesült',
    'Install the missing packages.': 'Telepítse a hiányzó csomagokat.',
    'Configure WireGuard under Network / Interfaces.': 'Állítsa be a WireGuardot a Hálózat / Interfészek menüpontban.',
    'Configure and enable DDNS under Services / Dynamic DNS.': 'Állítsa be és engedélyezze a DDNS-t a Szolgáltatások / Dinamikus DNS menüpontban.',
    'Start the WireGuard interface.': 'Indítsa el a WireGuard interfészt.',
    'WireGuard clients': 'WireGuard kliensek',
    'Client name': 'Kliens neve',
    'VPN IP address': 'VPN IP-cím',
    'Actions': 'Műveletek',
    'Enabled': 'Engedélyezve',
    'Disabled': 'Letiltva',
    'Enable': 'Engedélyezés',
    'Disable': 'Tiltás',
    'QR code': 'QR-kód',
    'Download': 'Letöltés',
    'Rename': 'Átnevezés',
    'Delete': 'Törlés',
    'New client': 'Új kliens',
    'Create': 'Létrehozás',
    'Cancel': 'Mégse',
    'Close': 'Bezárás',
    'Save': 'Mentés',
    'Refresh': 'Frissítés',
    'No clients configured': 'Nincs konfigurált kliens',
    'Client configuration is not available': 'A klienskonfiguráció nem érhető el',
    'Scan this QR code using the WireGuard application.': 'Olvassa be a QR-kódot a WireGuard alkalmazással.',
    'Delete this client?': 'Biztosan törli ezt a klienst?',
    'Operation failed': 'A művelet sikertelen',
    'Client name is invalid': 'Érvénytelen kliensnév',
    'Client not found': 'A kliens nem található',
    'DDNS is not configured': 'A DDNS nincs beállítva',
    'Client key mismatch': 'A kliens kulcsai nem egyeznek',
    'No free VPN address': 'Nincs szabad VPN IP-cím',
    'WireGuard is not running': 'A WireGuard nem működik',
    'Pending network changes': 'Nem mentett hálózati módosítások vannak',
    'QR code generation failed': 'A QR-kód előállítása sikertelen',
    'Unsupported VPN network': 'Nem támogatott VPN-hálózat',
    'DDNS does not guarantee external accessibility. CGNAT or an upstream router may prevent connections.': 'A DDNS nem garantálja a külső elérhetőséget. A CGNAT vagy egy másik router akadályozhatja a csatlakozást.'
};

function tr(s) {
    var lang = String(document.documentElement.lang || L.env.lang || 'en').toLowerCase();
    return lang.indexOf('hu') === 0 ? (HU[s] || s) : s;
}

var ERRORS = {
    invalid_vpn_address: "Invalid VPN address",
    invalid_port: "Invalid UDP port",
    lock_failed: "Network configuration is busy",
    already_initialized: "WireGuard already initialized",
    configuration_conflict: "NetworkPlus configuration conflict",
    firewall_zone_conflict: "LAN or WAN firewall zone conflict",
    vpn_network_conflict: "VPN network overlaps an existing network",
    vpn_port_conflict: "VPN port already in use",
    key_generation_failed: "Key generation failed",
    configuration_failed: "Configuration failed",
    rollback_failed: "Rollback failed; check router configuration",
    activation_failed: "Activation failed",
    deactivation_failed: "Deactivation failed",
    lan_not_found: "LAN network not found",
    file_creation_failed: "File creation failed",
    file_removal_failed: "File removal failed",
    not_initialized: "WireGuard is not initialized",
    invalid_client: "Invalid client",
    invalid_name: 'Client name is invalid',
    client_not_found: 'Client not found',
    ddns_not_configured: 'DDNS is not configured',
    configuration_not_available: 'Client configuration is not available',
    key_mismatch: 'Client key mismatch',
    no_free_address: 'No free VPN address',
    wireguard_not_running: 'WireGuard is not running',
    pending_network_changes: 'Pending network changes',
    qrcode_failed: 'QR code generation failed',
    unsupported_vpn_network: 'Unsupported VPN network'
};

function errorMessage(code) {
    ui.addNotification(null, E('p', {}, [
        tr('Operation failed') + ': ' +
        tr(ERRORS[code] || code || 'Unknown error')
    ]), 'danger');
}

function actionButton(label, handler, style, disabled) {
    return E('button', {
        'class': 'btn cbi-button ' + (style || ''),
        'style': 'margin:2px',
        'disabled': disabled ? true : null,
        'click': ui.createHandlerFn(null, handler)
    }, [tr(label)]);
}

function statusRow(label, ok, yes, no) {
    return E('tr', { 'class': 'tr' }, [
        E('td', { 'class': 'td' }, [label]),
        E('td', { 'class': 'td' }, [
            E('strong', {
                'style': 'color:' + (ok ? '#299447' : '#c0392b')
            }, [tr(ok ? yes : no)])
        ])
    ]);
}

function runAction(promise) {
    return promise.then(function(result) {
        if (!result || !result.success) {
            errorMessage(result && result.error);
            return;
        }

        ui.hideModal();
        window.location.reload();
    }).catch(function(err) {
        errorMessage(err.message);
    });
}

function initializeDialog() {
    var address = E('input', {
        'type': 'text', 'class': 'cbi-input-text',
        'value': '192.168.10.1/24', 'maxlength': '18'
    });
    var port = E('input', {
        'type': 'number', 'class': 'cbi-input-text',
        'value': '51820', 'min': '1', 'max': '65535', 'step': '1'
    });
    ui.showModal(tr('Initialize WireGuard'), [
        E('p', {}, tr('This creates a new dedicated VPN interface and permits VPN access from WAN to the router and LAN. Existing WireGuard interfaces are not modified.')),
        E('p', {}, tr('VPN server address (/24)')), address,
        E('p', {}, tr('Use a private IPv4 address ending in .1/24. Choose a network that is not already in use.')),
        E('p', {}, tr('UDP listen port')), port,
        E('div', { 'class': 'right', 'style': 'margin-top:20px' }, [
            actionButton('Cancel', function() { ui.hideModal(); }),
            actionButton('Initialize WireGuard', function() {
                var value = address.value.trim();
                var parts = value.split(/[./]/).map(Number);
                var valid = /^([0-9]{1,3}\.){3}1\/24$/.test(value) &&
                    parts.slice(0, 4).every(function(n) { return n >= 0 && n <= 255; }) &&
                    (parts[0] === 10 || (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31) || (parts[0] === 192 && parts[1] === 168));
                if (!valid) { errorMessage('invalid_vpn_address'); return; }
                var p = Number(port.value);
                if (!Number.isInteger(p) || p < 1 || p > 65535) { errorMessage('invalid_port'); return; }
                return runAction(callInitialize(value, p));
            }, 'cbi-button-positive')
        ])
    ]);
}

function nameDialog(client) {
    var input = E('input', {
        'type': 'text',
        'class': 'cbi-input-text',
        'maxlength': '80',
        'style': 'width:100%',
        'value': client ? client.name : ''
    });

    ui.showModal(tr(client ? 'Rename' : 'New client'), [
        E('p', {}, [tr('Client name')]),
        input,
        E('div', { 'class': 'right', 'style': 'margin-top:20px' }, [
            actionButton('Cancel', function() {
                ui.hideModal();
            }),
            actionButton(client ? 'Save' : 'Create', function() {
                var name = input.value.trim();

                if (!name) {
                    errorMessage('invalid_name');
                    return;
                }

                return runAction(client ?
                    callRename(client.id, name) :
                    callCreate(name));
            }, 'cbi-button-positive')
        ])
    ]);

    input.focus();
}

function showQR(client) {
    return callQR(client.id).then(function(result) {
        if (!result || !result.svg) {
            errorMessage(result && result.error);
            return;
        }

        var url = URL.createObjectURL(
            new Blob([result.svg], { type: 'image/svg+xml' })
        );

        var image = E('img', {
            'src': url,
            'style': 'width:320px;max-width:100%;height:auto;background:white'
        });

        image.addEventListener('load', function() {
            URL.revokeObjectURL(url);
        }, { once: true });

        image.addEventListener('error', function() {
            URL.revokeObjectURL(url);
        }, { once: true });

        ui.showModal(tr('QR code') + ' - ' + client.name, [
            E('p', {}, [tr('Scan this QR code using the WireGuard application.')]),
            E('div', { 'style': 'text-align:center;padding:15px' }, [image]),
            E('div', { 'class': 'right' }, [
                actionButton('Close', function() {
                    ui.hideModal();
                })
            ])
        ]);
    }).catch(function(err) {
        errorMessage(err.message);
    });
}

function downloadClient(client) {
    return callDownload(client.id).then(function(result) {
        if (!result || !result.config) {
            errorMessage(result && result.error);
            return;
        }

        var url = URL.createObjectURL(
            new Blob([result.config], { type: 'text/plain' })
        );

        var link = E('a', {
            'href': url,
            'download': client.name.replace(/[^a-zA-Z0-9_-]/g, '_') + '.conf'
        });

        document.body.appendChild(link);
        link.click();
        link.remove();

        setTimeout(function() {
            URL.revokeObjectURL(url);
        }, 1000);
    }).catch(function(err) {
        errorMessage(err.message);
    });
}

function deleteDialog(client) {
    ui.showModal(tr('Delete'), [
        E('p', {}, [tr('Delete this client?')]),
        E('p', {}, [client.name]),
        E('div', { 'class': 'right' }, [
            actionButton('Cancel', function() {
                ui.hideModal();
            }),
            actionButton('Delete', function() {
                return runAction(callDelete(client.id));
            }, 'cbi-button-negative')
        ])
    ]);
}

return view.extend({
    load: function() {
        return callStatus().then(function(status) {
            var packages = status.packages || {};

            var ready =
                Object.keys(packages).length > 0 &&
                Object.keys(packages).every(function(p) {
                    return packages[p] === true;
                }) &&
                status.wireguard_configured &&
                status.wireguard_running &&
                status.ddns_configured;

            if (!ready)
                return [status, [], false];

            return callClients().then(function(result) {
                return [status, result.clients || [], true];
            });
        });
    },

    render: function(data) {
        var status = data[0];
        var clients = data[1];
        var ready = data[2];

        var root = E('div', {}, [
            E('h2', {}, ['WireGuard VPN']),
            E('p', {}, [
                tr('Secure remote access to your home network')
            ])
        ]);

        var requirements = E('table', {
            'class': 'table'
        }, [
            E('tr', { 'class': 'tr table-titles' }, [
                E('th', { 'class': 'th' }, [tr('Requirement')]),
                E('th', { 'class': 'th' }, [tr('Status')])
            ])
        ]);

        var packages = status.packages || {};
        var missing = false;

        Object.keys(packages).forEach(function(pkg) {
            requirements.appendChild(
                statusRow(pkg, packages[pkg], 'Installed', 'Not installed')
            );

            if (!packages[pkg])
                missing = true;
        });

        requirements.appendChild(statusRow(
            tr('WireGuard configuration'),
            status.wireguard_configured,
            'Configured', 'Not configured'
        ));

        requirements.appendChild(statusRow(
            tr('WireGuard service'),
            status.wireguard_running,
            'Running', 'Not running'
        ));

        requirements.appendChild(statusRow(
            tr('DDNS configuration'),
            status.ddns_configured,
            'Configured', 'Not configured'
        ));

        root.appendChild(E('div', { 'class': 'cbi-section' }, [
            E('h3', {}, [tr('System requirements')]),
            requirements
        ]));

        if (!ready) {
            var warnings = [];

            if (missing)
                warnings.push('Install the missing packages.');

            if (!status.wireguard_configured)
                warnings.push('Initialize WireGuard using the button below.');

            if (status.wireguard_configured && !status.wireguard_running)
                warnings.push('Start the WireGuard interface.');

            if (!status.ddns_configured)
                warnings.push('Configure and enable DDNS under Services / Dynamic DNS.');

            root.appendChild(E('div', { 'class': 'alert-message warning' },
                warnings.map(function(message) {
                    return E('p', {}, [tr(message)]);
                })
            ));

            if (!missing && Object.keys(packages).length > 0 && !status.wireguard_configured)
                root.appendChild(actionButton('Initialize WireGuard', initializeDialog, 'cbi-button-positive'));

            root.appendChild(actionButton('Refresh', function() {
                window.location.reload();
            }));

            return root;
        }

        root.appendChild(E('div', { 'class': 'alert-message success' }, [
            tr('All requirements satisfied')
        ]));

        root.appendChild(E('div', { 'class': 'cbi-section' }, [
            E('p', {}, [
                E('strong', {}, [tr('DDNS hostname') + ': ']),
                status.ddns_host
            ]),
            E('p', {}, [
                tr('DDNS does not guarantee external accessibility. CGNAT or an upstream router may prevent connections.')
            ]),
            E('p', {}, [
                tr('Interface') + ': ' + status.interface +
                ' | ' + tr('Port') + ': ' + status.port + ' UDP' +
                ' | ' + tr('VPN address') + ': ' + status.address
            ])
        ]));

        var table = E('table', { 'class': 'table' }, [
            E('tr', { 'class': 'tr table-titles' }, [
                E('th', { 'class': 'th' }, [tr('Client name')]),
                E('th', { 'class': 'th' }, [tr('VPN IP address')]),
                E('th', { 'class': 'th' }, [tr('Status')]),
                E('th', { 'class': 'th' }, [tr('Actions')])
            ])
        ]);

        clients.forEach(function(client) {
            table.appendChild(E('tr', { 'class': 'tr' }, [
                E('td', { 'class': 'td' }, [client.name]),
                E('td', { 'class': 'td' }, [client.allowed_ips]),
                E('td', { 'class': 'td' }, [
                    E('strong', {
                        'style': 'color:' + (client.disabled ? '#c0392b' : '#299447')
                    }, [tr(client.disabled ? 'Disabled' : 'Enabled')])
                ]),
                E('td', { 'class': 'td' }, [
                    actionButton('QR code', function() {
                        return showQR(client);
                    }, 'cbi-button-action', !client.has_config),

                    actionButton('Download', function() {
                        return downloadClient(client);
                    }, '', !client.has_config),

                    actionButton('Rename', function() {
                        nameDialog(client);
                    }),

                    actionButton(client.disabled ? 'Enable' : 'Disable', function() {
                        return runAction(client.disabled ?
                            callEnable(client.id) :
                            callDisable(client.id));
                    }),

                    actionButton('Delete', function() {
                        deleteDialog(client);
                    }, 'cbi-button-negative')
                ])
            ]));
        });

        if (!clients.length) {
            table.appendChild(E('tr', { 'class': 'tr' }, [
                E('td', { 'class': 'td', 'colspan': '4' }, [
                    tr('No clients configured')
                ])
            ]));
        }

        root.appendChild(E('div', { 'class': 'cbi-section' }, [
            E('h3', {}, [tr('WireGuard clients')]),
            table,
            E('div', { 'style': 'text-align:right;margin-top:12px;margin-bottom:16px;' }, [
                actionButton('Refresh', function() {
                    window.location.reload();
                }),
                actionButton('New client', function() {
                    nameDialog(null);
                }, 'cbi-button-action')
            ])
        ]));

        return root;
    },

    handleSave: null,
    handleSaveApply: null,
    handleReset: null
});
