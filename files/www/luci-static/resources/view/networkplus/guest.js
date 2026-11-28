'use strict';
'require view';
'require rpc';
'require ui';

var callRadios = rpc.declare({
	object: 'networkplus-wifi',
	method: 'radios',
	expect: { radios: [] }
});

var callStatus = rpc.declare({
	object: 'networkplus-wifi',
	method: 'status',
	expect: { '': {} }
});

var callCreate = rpc.declare({
	object: 'networkplus-wifi',
	method: 'create',
	params: ['ssid', 'password', 'radios'],
	expect: { '': {} }
});

var callDelete = rpc.declare({
	object: 'networkplus-wifi',
	method: 'delete',
	expect: { '': {} }
});

return view.extend({

	load: function() {
		return Promise.all([
			callRadios(),
			callStatus()
		]);
	},

	getBandName: function(band) {
		switch (band) {
			case '2g':
				return '2.4 GHz';
			case '5g':
				return '5 GHz';
			case '6g':
				return '6 GHz';
			default:
				return band;
		}
	},

	showError: function(message) {
		ui.addNotification(null,
			E('p', {}, message),
			'error'
		);
	},

	render: function(data) {

		var self = this;
		var radios = data[0] || [];
		var status = data[1] || {};

		var content = E('div', {}, [
			E('h2', {}, _('Guest Wi-Fi')),

			E('div', { 'class': 'cbi-map-descr' },
				_('Create an isolated wireless network for guests with Internet access only.')
			)
		]);

		if (status.exists) {

			var bands = (status.radios || []).map(function(name) {

				var radio = radios.find(function(item) {
					return item.radio === name;
				});

				return radio
					? self.getBandName(radio.band)
					: name;

			});

			var table = E('table', {
				'class': 'table'
			}, [

				E('tr', { 'class': 'tr table-titles' }, [
					E('th', { 'class': 'th' }, _('Parameter')),
					E('th', { 'class': 'th' }, _('Value'))
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Network name (SSID)')),
					E('td', { 'class': 'td' }, status.ssid || '-')
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('IP address')),
					E('td', { 'class': 'td' }, status.ipaddr || '-')
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Frequency bands')),
					E('td', { 'class': 'td' }, bands.join(', '))
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Status')),
					E('td', { 'class': 'td' },
						E('strong', {
							'style': 'color:' + (status.active ? '#008800' : '#cc0000')
						}, status.active ? _('Active') : _('Inactive'))
					)
				])

			]);

			var deleteButton = E('button', {
				'class': 'cbi-button cbi-button-negative',

				'click': ui.createHandlerFn(this, function() {

					ui.showModal(_('Delete guest network'), [

						E('p', {},
							_('Do you want to delete the guest Wi-Fi network?')
						),

						E('p', {},
							_('All associated network, DHCP and firewall settings will be removed.')
						),

						E('div', { 'class': 'right' }, [

							E('button', {
								'class': 'btn',
								'click': ui.hideModal
							}, _('Cancel')),

							' ',

							E('button', {
								'class': 'cbi-button cbi-button-negative',

								'click': ui.createHandlerFn(self, function() {

									ui.showModal(_('Please wait'), [
										E('p', { 'class': 'spinning' },
											_('Deleting guest network...')
										)
									]);

									return callDelete().then(function(result) {

										ui.hideModal();

										if (!result.success) {
											self.showError(
												_('Failed to delete guest network.')
											);
											return;
										}

										window.location.reload();

									}).catch(function(error) {

										ui.hideModal();
										self.showError(error.message);

									});
								})

							}, _('Delete'))

						])

					]);
				})

			}, _('Delete guest network'));

			content.appendChild(E('div', {
				'class': 'cbi-section'
			}, [
				table,
				E('p', {}, deleteButton)
			]));

		} else {

			var ssidInput = E('input', {
				'type': 'text',
				'class': 'cbi-input-text',
				'maxlength': '32',
				'placeholder': _('Guest Wi-Fi')
			});

			var passwordInput = E('input', {
				'type': 'password',
				'class': 'cbi-input-text',
				'maxlength': '63',
				'autocomplete': 'new-password'
			});

			var showPassword = E('input', {
				'type': 'checkbox',
				'change': function() {
					passwordInput.type = this.checked
						? 'text'
						: 'password';
				}
			});

			var radioInputs = [];

			var radioContainer = E('div', {});

			radios.forEach(function(radio) {

				var checkbox = E('input', {
					'type': 'checkbox',
					'checked': true,
					'value': radio.radio
				});

				radioInputs.push(checkbox);

				radioContainer.appendChild(
					E('label', {
						'style': 'display:block;margin-bottom:8px;'
					}, [
						checkbox,
						' ',
						self.getBandName(radio.band),
						' (' + radio.radio + ')'
					])
				);

			});

			var createButton = E('button', {
				'class': 'cbi-button cbi-button-positive',

				'click': ui.createHandlerFn(this, function() {

					var ssid = ssidInput.value.trim();
					var password = passwordInput.value;

					var selectedRadios = radioInputs
						.filter(function(input) {
							return input.checked;
						})
						.map(function(input) {
							return input.value;
						});

					if (!ssid) {
						self.showError(_('Please enter a network name.'));
						return;
					}

					if (new TextEncoder().encode(ssid).length > 32) {
						self.showError(_('The network name must not exceed 32 bytes.'));
						return;
					}

					var passwordLength =
						new TextEncoder().encode(password).length;

					if (passwordLength < 8 || passwordLength > 63) {
						self.showError(
							_('The password must contain between 8 and 63 bytes.')
						);
						return;
					}

					if (!selectedRadios.length) {
						self.showError(
							_('Please select at least one frequency band.')
						);
						return;
					}

					ui.showModal(_('Please wait'), [
						E('p', { 'class': 'spinning' },
							_('Creating guest network...')
						)
					]);

					return callCreate(
						ssid,
						password,
						selectedRadios.join(' ')
					).then(function(result) {

						ui.hideModal();

						if (!result.success) {
							self.showError(
								_('Failed to create guest network.')
							);
							return;
						}

						window.location.reload();

					}).catch(function(error) {

						ui.hideModal();
						self.showError(error.message);

					});
				})

			}, _('Create guest network'));

			if (!radios.length)
				createButton.disabled = true;

			var form = E('div', {
				'class': 'cbi-section'
			}, [

				E('h3', {}, _('Create guest network')),

				E('div', { 'class': 'cbi-value' }, [
					E('label', { 'class': 'cbi-value-title' },
						_('Network name (SSID)')
					),
					E('div', { 'class': 'cbi-value-field' },
						ssidInput
					)
				]),

				E('div', { 'class': 'cbi-value' }, [
					E('label', { 'class': 'cbi-value-title' },
						_('Password')
					),
					E('div', { 'class': 'cbi-value-field' }, [
						passwordInput,
						E('label', {
							'style': 'display:inline-block;margin-left:8px;white-space:nowrap;'
						}, [
							showPassword,
							' ',
							_('Show password')
						])
					])
				]),

				E('div', { 'class': 'cbi-value' }, [
					E('label', { 'class': 'cbi-value-title' },
						_('Frequency bands')
					),
					E('div', { 'class': 'cbi-value-field' },
						radioContainer
					)
				]),

				E('p', {}, createButton)

			]);

			content.appendChild(form);

		}

		content.appendChild(E('div', {
			'class': 'cbi-section'
		}, [

			E('h3', {}, _('Network access')),

			E('table', { 'class': 'table' }, [

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Internet access')),
					E('td', { 'class': 'td' },
						E('strong', { 'style': 'color:#008800' },
							_('Allowed')
						)
					)
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Local network access')),
					E('td', { 'class': 'td' },
						E('strong', { 'style': 'color:#cc0000' },
							_('Blocked')
						)
					)
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Router administration')),
					E('td', { 'class': 'td' },
						E('strong', { 'style': 'color:#cc0000' },
							_('Blocked')
						)
					)
				]),

				E('tr', { 'class': 'tr' }, [
					E('td', { 'class': 'td' }, _('Client isolation')),
					E('td', { 'class': 'td' },
						E('strong', { 'style': 'color:#008800' },
							_('Enabled')
						)
					)
				])

			])

		]));

		return content;
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null

});
