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
		var serviceRows = {};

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

		function setBusy(active, activeService) {

			busy = active;

			services.forEach(function(service) {

				var row = serviceRows[service.id];

				row.button.disabled =
					active || (!row.port && !row.enabled);

				row.button.classList.toggle(
					'spinning',
					active && service.id === activeService
				);

			});
		}

		function updateStatus(data) {

			services.forEach(function(service) {

				var row = serviceRows[service.id];
				var info = data[service.id] || {};

				row.enabled = info.status === 'enabled';
				row.port = info.port || '';

				row.portCell.textContent =
					row.port || _('Unavailable');

				row.status.textContent =
					row.enabled ? _('Enabled') : _('Disabled');

				row.status.style.color =
					row.enabled ? '#008800' : '#cc0000';

				row.button.textContent =
					row.enabled ? _('Disable') : _('Enable');

				row.button.classList.toggle(
					'cbi-button-negative',
					row.enabled
				);

				row.button.classList.toggle(
					'cbi-button-positive',
					!row.enabled
				);

			});
		}

		function changeAccess(service) {

			if (busy)
				return;

			var row = serviceRows[service.id];

			var action = row.enabled
				? callDisable
				: callEnable;

			setBusy(true, service.id);

			return Promise.resolve().then(function() {

				return action(service.id);

			}).then(function(result) {

				if (!result || !result.success) {

					ui.addNotification(null,
						E('p', {}, _('Failed to modify the firewall rule.')),
						'error'
					);

				}

				return callStatus();

			}).then(function(result) {

				updateStatus(result);

			}).catch(function(error) {

				ui.addNotification(null,
					E('p', {},
						_('Communication error: %s').format(error.message)
					),
					'error'
				);

			}).finally(function() {

				setBusy(false);

			});
		}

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

			var portCell = E('td', {
				'class': 'td'
			}, port || _('Unavailable'));

			var button = E('button', {
				'class': enabled
					? 'cbi-button cbi-button-negative'
					: 'cbi-button cbi-button-positive',

				'type': 'button',

				'click': function() {

					return changeAccess(service);

				}

			}, enabled ? _('Disable') : _('Enable'));

			button.disabled = !port && !enabled;

			serviceRows[service.id] = {
				enabled: enabled,
				port: port,
				portCell: portCell,
				status: status,
				button: button
			};

			table.appendChild(E('tr', { 'class': 'tr' }, [

				E('td', { 'class': 'td' },
					E('strong', {}, service.name)
				),

				E('td', { 'class': 'td' },
					service.description
				),

				portCell,

				E('td', { 'class': 'td' },
					status
				),

				E('td', { 'class': 'td' },
					button
				)

			]));

		});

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
