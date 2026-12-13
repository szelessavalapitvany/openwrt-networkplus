'use strict';
'require view';
'require rpc';
'require ui';

var callStatus = rpc.declare({
	object: 'networkplus',
	method: 'status',
	expect: { '': {} }
});

var callEnable = rpc.declare({
	object: 'networkplus',
	method: 'enable',
	params: ['service'],
	expect: { '': {} }
});

var callDisable = rpc.declare({
	object: 'networkplus',
	method: 'disable',
	params: ['service'],
	expect: { '': {} }
});

return view.extend({

	load: function() {
		return callStatus();
	},

	render: function(data) {

		var busy = false;
		var actionButtons = [];

		function setBusy(active, activeButton) {

			busy = active;

			actionButtons.forEach(function(item) {

				item.button.disabled = active || item.unavailable;

				item.button.classList.toggle(
					'spinning',
					active && item.button === activeButton
				);

			});
		}

		var services = [
			{
				id: 'luci',
				name: 'LuCI',
				description: _('Router Administration')
			},
			{
				id: 'ssh',
				name: 'SSH',
				description: _('Remote Terminal')
			},
			{
				id: 'domoticz',
				name: 'Domoticz',
				description: _('Smart Home')
			}
		];

		var table = E('table', {
			'class': 'table'
		}, [
			E('tr', { 'class': 'tr table-titles' }, [
				E('th', { 'class': 'th' }, _('Service')),
				E('th', { 'class': 'th' }, _('Description')),
				E('th', { 'class': 'th' }, _('Current Port')),
				E('th', { 'class': 'th' }, _('Status')),
				E('th', { 'class': 'th' }, _('Action'))
			])
		]);

		services.forEach(function(service) {

			var info = data[service.id] || {};
			var enabled = info.status === 'enabled';
			var port = info.port || '';

			var status = E('strong', {
				'style': 'color:' + (enabled ? '#008800' : '#cc0000')
			}, enabled ? _('Enabled') : _('Disabled'));

			var button = E('button', {
				'class': enabled
					? 'cbi-button cbi-button-negative'
					: 'cbi-button cbi-button-positive',

				'click': function() {

					if (busy)
						return;

					ui.showModal(
						enabled ? _('Disable remote access') : _('Enable remote access'),
						[
							E('p', {}, enabled
								? _('Do you want to disable remote access to %s?').format(service.name)
								: _('Do you want to enable remote access to %s?').format(service.name)
							),

							E('p', {}, enabled
								? _('The corresponding firewall rule will be deleted.')
								: _('Direct access from the Internet may pose a security risk. Using a VPN is recommended.')
							),

							E('div', {
								'class': 'right'
							}, [
								E('button', {
									'class': 'btn',
									'click': ui.hideModal
								}, _('Cancel')),

								' ',

								E('button', {
									'class': enabled
										? 'cbi-button cbi-button-negative'
										: 'cbi-button cbi-button-positive',

									'click': function() {

										if (busy)
											return;

										var action = enabled
											? callDisable
											: callEnable;

										setBusy(true, button);

										ui.hideModal();

										return Promise.resolve().then(function() {

											return action(service.id);

										}).then(function(result) {

											if (!result || !result.success) {

												ui.addNotification(null,
													E('p', {}, _('Failed to modify the firewall rule.')),
													'error'
												);

												setBusy(false);

												return;
											}

											window.location.reload();

										}).catch(function(error) {

											ui.addNotification(null,
												E('p', {}, _('Communication error: %s').format(error.message)),
												'error'
											);

											setBusy(false);

										});
									}

								}, enabled ? _('Disable') : _('Enable'))
							])
						]
					);
				}

			}, enabled ? _('Disable') : _('Enable'));

			var unavailable = !port && !enabled;

			button.disabled = unavailable;

			actionButtons.push({
				button: button,
				unavailable: unavailable
			});

			table.appendChild(E('tr', { 'class': 'tr' }, [

				E('td', { 'class': 'td' },
					E('strong', {}, service.name)
				),

				E('td', { 'class': 'td' },
					service.description
				),

				E('td', { 'class': 'td' },
					port || _('Unavailable')
				),

				E('td', { 'class': 'td' },
					status
				),

				E('td', { 'class': 'td' },
					button
				)

			]));

		}, this);

		return E('div', {}, [

			E('h2', {}, _('Remote Access')),

			E('div', { 'class': 'cbi-map-descr' },
				_('Enable or disable direct access to router services from the Internet.')
			),

			E('div', { 'class': 'cbi-section' }, [
				table
			]),

			E('div', { 'class': 'alert-message warning' },
				_('For security reasons, remote access through WireGuard or OpenVPN is recommended.')
			)

		]);
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null

});
