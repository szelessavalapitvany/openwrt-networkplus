'use strict';
'require view';
'require rpc';
'require ui';
'require dom';
'require poll';

L.env.rpctimeout = 240;

var callStatus = rpc.declare({
	object: 'networkplus-kids',
	method: 'status',
	expect: { networks: [] }
});

var callProfiles = rpc.declare({
	object: 'networkplus-kids',
	method: 'profiles',
	expect: { profiles: [] }
});

var callProfileCreate = rpc.declare({
	object: 'networkplus-kids',
	method: 'profile_create',
	params: [ 'name', 'wifi', 'internet', 'lan', 'url_filter', 'url_list', 'port_filter', 'port_list' ]
});

var callProfileModify = rpc.declare({
	object: 'networkplus-kids',
	method: 'profile_modify',
	params: [ 'profile', 'name', 'wifi', 'internet', 'lan', 'url_filter', 'url_list', 'port_filter', 'port_list' ]
});

var callProfileDelete = rpc.declare({
	object: 'networkplus-kids',
	method: 'profile_delete',
	params: [ 'profile' ]
});

var callRadios = rpc.declare({
	object: 'networkplus-kids',
	method: 'radios',
	expect: { radios: [] }
});

var callCreate = rpc.declare({
	object: 'networkplus-kids',
	method: 'create',
	params: [ 'ssid', 'password', 'radios' ]
});

var callDetails = rpc.declare({
	object: 'networkplus-kids',
	method: 'details',
	params: [ 'network' ]
});

var callSchedule = rpc.declare({
	object: 'networkplus-kids',
	method: 'schedule',
	params: [ 'network' ]
});

var callModify = rpc.declare({
	object: 'networkplus-kids',
	method: 'modify',
	params: [
		'network',
		'ssid',
		'password',
		'radios',
		'mon',
		'tue',
		'wed',
		'thu',
		'fri',
		'sat',
		'sun'
	]
});

var callDelete = rpc.declare({
	object: 'networkplus-kids',
	method: 'delete',
	params: [ 'network' ]
});

var callCurrent = rpc.declare({
	object: 'networkplus-kids',
	method: 'current',
	expect: { networks: [] }
});

var callOverride = rpc.declare({
	object: 'networkplus-kids',
	method: 'override',
	params: [ 'network', 'profile', 'duration' ]
});

var callCancelOverride = rpc.declare({
	object: 'networkplus-kids',
	method: 'cancel_override',
	params: [ 'network' ]
});

var DAYS = [
	'mon',
	'tue',
	'wed',
	'thu',
	'fri',
	'sat',
	'sun'
];

return view.extend({

	handleSave: null,
	handleSaveApply: null,
	handleReset: null,

	load: function() {

		return Promise.all([
			callStatus(),
			callProfiles(),
			callRadios(),
			callCurrent()
		]);

	},

	profileName: function(profile) {

		var defaults = { disabled: 'Disabled', full: 'Full Access', domoticz: 'Domoticz Only' };
		if (profile.name && profile.name !== defaults[profile.id])
			return profile.name;

		switch (profile.id) {

			case 'disabled':
				return _('Disabled');

			case 'full':
				return _('Full Access');

			case 'domoticz':
				return _('Domoticz Only');

			default:
				return profile.name || profile.id;

		}

	},

	profileNameById: function(profiles, id) {

		var profile = profiles.find(function(item) {

			return item.id === id;

		});

		if (profile)
			return this.profileName(profile);

		return id === 'failsafe' ? _('Safety lock') : id || _('Unknown');

	},

	radioName: function(radio) {

		switch (radio.band) {

			case '2g':
				return '2.4 GHz';

			case '5g':
				return '5 GHz';

			case '6g':
				return '6 GHz';

			default:
				return radio.id;

		}

	},

	dayName: function(day) {

		switch (day) {

			case 'mon':
				return _('Monday');

			case 'tue':
				return _('Tuesday');

			case 'wed':
				return _('Wednesday');

			case 'thu':
				return _('Thursday');

			case 'fri':
				return _('Friday');

			case 'sat':
				return _('Saturday');

			case 'sun':
				return _('Sunday');

		}

		return day;

	},

	pad: function(value) {

		return String(value).padStart(2, '0');

	},

	formatRemaining: function(seconds) {

		seconds = Math.max(0, Math.ceil(seconds));

		var hours = Math.floor(seconds / 3600);

		var minutes =
			Math.floor((seconds % 3600) / 60);

		var secs = seconds % 60;

		return this.pad(hours) + ':' +
			this.pad(minutes) + ':' +
			this.pad(secs);

	},

	checkResult: function(result) {

		if (!result || !result.success) {

			throw new Error(
				result && result.message
					? result.message
					: _('Operation failed')
			);

		}

		return result;

	},

	clearMessage: function() {

		if (this.messageContainer)
			dom.content(this.messageContainer, []);

	},

	showError: function(error) {

		this.clearMessage();

		this.messageContainer.appendChild(

			E('div', {
				'class': 'alert-message error'
			}, String(error.message || error))

		);

	},

	showSuccess: function(message) {

		this.clearMessage();

		this.messageContainer.appendChild(

			E('div', {
				'class': 'alert-message',
				'style': 'background:#e8f5e9;color:#216b32;border:1px solid #a5d6a7;'
			}, message)

		);

	},

	refresh: function() {

		var self = this;

		return this.load().then(function(data) {

			dom.content(
				self.container,
				self.renderContent(data)
			);

		});

	},

	updateCountdowns: function() {

		var self = this;
		var refreshNeeded = false;

		Object.keys(this.networkStates || {}).forEach(
			function(id) {

				var state = self.networkStates[id];

				if (
					!state ||
					!state.remainingField ||
					!state.remainingField.isConnected
				) {

					return;

				}

				if (!state.overrideActive)
					return;

				var elapsed = Math.floor(
					(performance.now() - state.receivedAt) / 1000
				);

				var remaining = Math.max(
					0,
					state.remaining - elapsed
				);

				dom.content(
					state.remainingField,
					self.formatRemaining(remaining)
				);

				if (remaining === 0 && !state.expiryRefreshRequested) {
					state.expiryRefreshRequested = true;
					state.expiryPending = true;
					dom.content(state.overrideStatusField, _('Waiting for profile application'));
					state.overrideStatusField.style.color = '#b7791f';
					state.activateButton.disabled = true;
					state.cancelButton.disabled = true;
					state.profileSelector.disabled = true;
					state.durationInput.disabled = true;
					refreshNeeded = true;
				}

			}
		);

		if (refreshNeeded) {
			return self.refreshCurrentAfterAction().catch(function(error) {
				console.error('Network+ Managed Wi-Fi expiry:', error);
			});
		}

	},

	updateCurrentState: function(current) {

		var state = this.networkStates[current.id];

		if (!state)
			return;

		var activeProfile = current.active_profile;

		var profile = state.profiles.find(function(item) {

			return item.id === activeProfile;

		});

		dom.content(
			state.activeProfileField,
			this.profileNameById(
				state.profiles,
				activeProfile
			)
		);

		var wifiEnabled = !!profile && (profile.wifi === true || profile.wifi === 1 || profile.wifi === '1');

		var unrestricted = wifiEnabled && profile.internet === 'all' && profile.lan === 'all' &&
			(!profile.url_filter || profile.url_filter === 'none') &&
			(!profile.port_filter || profile.port_filter === 'none');

		state.activeProfileField.style.color = !wifiEnabled ? '#c0392b' : unrestricted ? '#27863c' : '#b7791f';
		state.wifiStatus.style.color = wifiEnabled ? '#27863c' : '#c0392b';
		dom.content(state.wifiStatus, wifiEnabled ? _('Enabled') : _('Disabled'));

		state.overrideActive =
			current.override_active === true ||
			current.override_active === 1;

		state.remaining = Math.max(
			0,
			Number(current.override_remaining) || 0
		);

		state.receivedAt = performance.now();

		var profilePending = current.effective_profile !== current.active_profile;
		state.expiryPending = !state.overrideActive && profilePending;
		if (state.overrideActive && state.remaining > 0)
			state.expiryRefreshRequested = false;
		else if (!state.overrideActive)
			state.expiryRefreshRequested = false;

		if (state.overrideActive) {

			dom.content(
				state.overrideStatusField,
				_('Active')
			);

			state.overrideStatusField.style.color =
				'#b7791f';

			dom.content(
				state.overrideProfileField,
				this.profileNameById(
					state.profiles,
					current.override_profile
				)
			);

			dom.content(
				state.remainingField,
				this.formatRemaining(state.remaining)
			);

			state.activeInfo.style.display = '';

		} else {

			dom.content(
				state.overrideStatusField,
				state.expiryPending ? _('Waiting for profile application') : _('Inactive')
			);

			state.overrideStatusField.style.color = state.expiryPending ? '#b7791f' : '';

			dom.content(
				state.remainingField,
				'00:00:00'
			);

			state.activeInfo.style.display = 'none';

		}

		if (!state.busy) {

			state.activateButton.disabled =
				state.overrideActive || state.expiryPending;

			state.cancelButton.disabled =
				!state.overrideActive;

			state.profileSelector.disabled =
				state.overrideActive || state.expiryPending;

			state.durationInput.disabled =
				state.overrideActive || state.expiryPending;

		}

		if (
			current.effective_profile !==
			current.active_profile
		) {

			state.pendingInfo.style.display = '';

			dom.content(
				state.pendingInfo,
				_('Waiting for profile application') +
				': ' +
				this.profileNameById(
					state.profiles,
					current.effective_profile
				)
			);

		} else {

			state.pendingInfo.style.display = 'none';

		}

	},

	refreshCurrent: function() {

		var self = this;

		if (this.currentRequest)
			return this.currentRequest;

		this.currentRequest = callCurrent()

			.then(function(networks) {

				networks.forEach(function(current) {

					self.updateCurrentState(current);

				});

				return networks;

			})

			.finally(function() {

				self.currentRequest = null;

			});

		return this.currentRequest;

	},

	refreshCurrentAfterAction: function() {

		var self = this;

		return Promise.resolve(this.currentRequest)

			.catch(function() {})

			.then(function() {

				return self.refreshCurrent();

			});

	},

	validateNetwork: function(ssid, password, radios) {

		if (!ssid) {

			return _('Please enter an SSID.');

		}

		if (new TextEncoder().encode(ssid).length > 32) {

			return _('The network name must not exceed 32 bytes.');

		}

		var length =
			new TextEncoder().encode(password).length;

		if (length < 8 || length > 63) {

			return _('The password must contain between 8 and 63 bytes.');

		}

		if (!radios.length) {

			return _('Please select at least one frequency band.');

		}

		return null;

	},

	createRadioInputs: function(radios, selected) {

		var self = this;
		var inputs = [];

		var container = E('div', {
			'style': 'display:flex;gap:12px;flex-wrap:wrap;'
		});

		radios.forEach(function(radio) {

			var input = E('input', {
				'type': 'checkbox'
			});

			input.checked =
				selected.indexOf(radio.id) !== -1;

			inputs.push({
				id: radio.id,
				input: input
			});

			container.appendChild(

				E('label', {
					'style': 'white-space:nowrap;'
				}, [

					input,

					' ',

					self.radioName(radio)

				])

			);

		});

		return {
			container: container,
			inputs: inputs
		};

	},

	selectedRadios: function(inputs) {

		return inputs.filter(function(item) {

			return item.input.checked;

		}).map(function(item) {

			return item.id;

		});

	},

	createPasswordField: function(value) {

		var password = E('input', {
			'type': 'password',
			'class': 'cbi-input-text',
			'maxlength': '63',
			'autocomplete': 'new-password',
			'value': value || '',
			'style': 'width:160px;min-width:0;'
		});

		var show = E('input', {
			'type': 'checkbox',

			'change': function(ev) {

				password.type = ev.target.checked
					? 'text'
					: 'password';

			}

		});

		var container = E('div', {
			'style': 'display:flex;align-items:center;gap:8px;flex-wrap:wrap;'
		}, [

			password,

			E('label', {
				'style': 'white-space:nowrap;'
			}, [

				show,

				' ',

				_('Show password')

			])

		]);

		return {
			input: password,
			container: container
		};

	},

	createProgressIndicator: function() {

		var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">' +
			'<circle cx="12" cy="12" r="9" fill="none" stroke="#888" stroke-opacity="0.25" stroke-width="3"/>' +
			'<path d="M12 3 A9 9 0 0 1 21 12" fill="none" stroke="#888" stroke-width="3" stroke-linecap="round">' +
			'<animateTransform attributeName="transform" type="rotate" from="0 12 12" to="360 12 12" dur="0.8s" repeatCount="indefinite"/>' +
			'</path></svg>';

		return E('img', {
			'src': 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg),
			'alt': _('Loading...'),
			'role': 'status',
			'style': 'display:none;width:24px;height:24px;margin:0 0 0 auto;'
		});

	},

	createNetwork: function(radios) {

		var self = this;

		this.clearMessage();

		var ssid = E('input', {
			'type': 'text',
			'class': 'cbi-input-text',
			'maxlength': '32',
			'placeholder': _('Managed Wi-Fi SSID')
		});

		var password = this.createPasswordField('');

		var radioFields = this.createRadioInputs(

			radios,

			radios.map(function(radio) {

				return radio.id;

			})

		);

		var errorBox = E('div', {
			'class': 'alert-message error',
			'style': 'display:none;'
		});

		var progressBox = this.createProgressIndicator();

		var cancelButton = E('button', {
			'class': 'btn',

			'click': function() {

				ui.hideModal();

			}

		}, _('Cancel'));

		var createButton = E('button', {
			'class': 'btn cbi-button-positive',

			'click': function() {

				var name = ssid.value.trim();
				var key = password.input.value;

				var selected = self.selectedRadios(
					radioFields.inputs
				);

				var error = self.validateNetwork(
					name,
					key,
					selected
				);

				errorBox.style.display = 'none';

				if (error) {

					dom.content(errorBox, error);
					errorBox.style.display = '';
					errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

					return;

				}

				createButton.disabled = true;
				cancelButton.disabled = true;
				buttons.style.display = 'none';
				progressBox.style.display = 'block';

				return callCreate(
					name,
					key,
					selected.join(' ')
				)

					.then(function(result) {

						self.checkResult(result);

						ui.hideModal();

						return self.refresh();

					})

					.then(function() {

						self.showSuccess(
							_('Managed Wi-Fi network created successfully.')
						);

					})

					.catch(function(error) {

						if (errorBox.isConnected) {

							dom.content(
								errorBox,
								String(error.message || error)
							);

							errorBox.style.display = '';
							errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

						} else {

							self.showError(error);

						}

					})

					.finally(function() {

						progressBox.style.display = 'none';
						createButton.disabled = false;
						cancelButton.disabled = false;
						buttons.style.display = '';

					});

			}

		}, _('Create network'));

		var buttons = E('span', {}, [cancelButton, ' ', createButton]);

		ui.showModal(_('Create Managed Wi-Fi'), [

			E('p', {},
				_('The network starts with the Full Access profile.')
			),


			E('div', {
				'style': 'margin:12px 0;'
			}, [

				E('p', {}, _('SSID')),

				ssid

			]),

			E('div', {
				'style': 'margin:12px 0;'
			}, [

				E('p', {}, _('Password')),

				password.container

			]),

			E('div', {
				'style': 'margin:12px 0;'
			}, [

				E('p', {}, _('Frequency bands')),

				radioFields.container

			]),

			errorBox,

			E('div', {
				'class': 'right'
			}, [

				progressBox,

				buttons

			])

		]);

		ssid.focus();

	},

	deleteNetwork: function(network) {

		var self = this;

		this.clearMessage();

		var progressBox = this.createProgressIndicator();
		var errorBox = E('div', { 'class': 'alert-message error', 'style': 'display:none;margin:8px 0;' });

		var cancelButton = E('button', {
			'class': 'btn',

			'click': function() {

				ui.hideModal();

			}

		}, _('Cancel'));

		var deleteButton = E('button', {
			'class': 'btn cbi-button-negative',

			'click': function() {

				errorBox.style.display = 'none';
				deleteButton.disabled = true;
				cancelButton.disabled = true;
				buttons.style.display = 'none';
				progressBox.style.display = 'block';

				return callDelete(network.id)

					.then(function(result) {

						self.checkResult(result);

						ui.hideModal();

						delete self.networkStates[network.id];

						var section = document.getElementById(
							'kids-editor-' + network.id
						);

						if (section)
							section.remove();

						if (!self.networkContainer.children.length) {

							self.networkContainer.appendChild(

								E('p', {},
									_('No Managed Wi-Fi networks configured.')
								)

							);

						}

						self.showSuccess(
							_('Managed Wi-Fi network deleted successfully.')
						);

					})

					.catch(function(error) {

						if (errorBox.isConnected) {
							dom.content(errorBox, String(error.message || error));
							errorBox.style.display = '';
							errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });
						} else {
							self.showError(error);
						}

					})

					.finally(function() {

						progressBox.style.display = 'none';
						deleteButton.disabled = false;
						cancelButton.disabled = false;
						buttons.style.display = '';

					});

			}

		}, _('Delete'));

		var buttons = E('span', {}, [cancelButton, ' ', deleteButton]);

		ui.showModal(_('Delete Managed Wi-Fi'), [

			E('p', {},
				_('Are you sure you want to delete this network?')
			),

			E('p', {}, [

				E('strong', {}, network.ssid)

			]),

			errorBox,

			E('div', {
				'class': 'right'
			}, [

				progressBox,

				buttons

			])

		]);

	},

	normalizeSchedule: function(source) {

		var schedule = {};

		DAYS.forEach(function(day) {

			var entries = source && source[day];

			if (!Array.isArray(entries) || !entries.length) {

				schedule[day] = [{
					minute: 0,
					profile: 'failsafe'
				}];

				return;

			}

			schedule[day] = entries.map(function(entry) {

				return {
					minute: Number(entry.minute),
					profile: entry.profile
				};

			});

		});

		return schedule;

	},

	profileSelector: function(profiles, value) {

		var self = this;

		var selector = E('select', {
			'data-access-profile': '1',
			'class': 'cbi-input-select',
			'style': 'width:180px;min-width:0;'
		}, profiles.map(function(profile) {

			return E('option', {
				'value': profile.id
			}, self.profileName(profile));

		}));

		if (value && !profiles.some(function(p) { return p.id === value; }))
			selector.appendChild(E('option', { 'value': value, 'disabled': true }, self.profileNameById(profiles, value) + ' (' + _('Unavailable') + ')'));
		selector.value = value;

		return selector;

	},

	renderSchedule: function(schedule, profiles) {

		var self = this;
		var activeDay = 'mon';

		var container = E('div', {});

		var dayButtons = {};

		var dayContainer = E('div', {
			'style': 'display:flex;align-items:center;gap:4px;flex-wrap:wrap;margin:12px 0;'
		});

		DAYS.forEach(function(day) {

			var button = E('button', {
				'type': 'button',
				'class': 'btn',

				'click': function() {

					activeDay = day;

					updateDayButtons();

					renderDay();

				}

			}, self.dayName(day));

			dayButtons[day] = button;

			dayContainer.appendChild(button);

		});

		var copyButton = E('button', {
			'type': 'button',
			'class': 'btn cbi-button-action',
			'style': 'white-space:nowrap;margin:0;',

			'click': function() {

				var source = schedule[activeDay];
				var index = DAYS.indexOf(activeDay);

				DAYS.slice(index + 1).forEach(function(day) {

					schedule[day] = source.map(function(entry) {

						return {
							minute: entry.minute,
							profile: entry.profile
						};

					});

				});

			}

		}, _('Copy') + ' →');

		function updateDayButtons() {

			DAYS.forEach(function(day) {

				var button = dayButtons[day];

				var selected = day === activeDay;

				button.style.cssText =
					'min-width:85px;' +
					'padding:6px 12px;' +
					'margin:0;' +
					'white-space:nowrap;' +
					'cursor:pointer;' +
					'border:1px solid #aaa;' +
					'font-weight:bold;' +
					'background:' +
						(selected ? '#007596' : '#e5e5e5') +
					';color:' +
						(selected ? '#ffffff' : '#333333') +
					';';

				button.setAttribute(
					'aria-pressed',
					selected ? 'true' : 'false'
				);

			});

			if (activeDay === 'sun') {

				copyButton.remove();

			} else {

				dayContainer.insertBefore(
					copyButton,
					dayButtons[DAYS[DAYS.indexOf(activeDay) + 1]]
				);

			}

		}

		var tableContainer = E('div', {});

		var addButton = E('button', {
			'class': 'btn cbi-button-positive',

			'click': function() {

				var entries = schedule[activeDay];

				var last =
					entries[entries.length - 1].minute;

				if (last >= 1439)
					return;

				entries.push({

					minute: last + 1,

					profile: 'full'

				});

				renderDay();

			}

		}, _('Add time'));

		function renderDay() {

			var entries = schedule[activeDay];

			var table = E('table', {
				'class': 'table',
				'style': 'width:100%;'
			}, [

				E('tr', {
					'class': 'tr table-titles'
				}, [

					E('th', {
						'class': 'th'
					}, _('Hour')),

					E('th', {
						'class': 'th'
					}, _('Minute')),

					E('th', {
						'class': 'th'
					}, _('Access profile')),

					E('th', {
						'class': 'th'
					}, _('Actions'))

				])

			]);

			entries.forEach(function(entry, index) {

				var hourField;
				var minuteField;
				var deleteField;

				var profileField =
					self.profileSelector(
						profiles,
						entry.profile
					);

				profileField.addEventListener(
					'change',
					function(ev) {

						entry.profile = ev.target.value;

					}
				);

				if (index === 0) {

					hourField = E('strong', {}, '00');

					minuteField = E('strong', {}, '00');

					deleteField = E('span', {});

				} else {

					var minimum =
						entries[index - 1].minute + 1;

					var maximum =
						index < entries.length - 1
							? entries[index + 1].minute - 1
							: 1439;

					var currentHour =
						Math.floor(entry.minute / 60);

					var currentMinute =
						entry.minute % 60;

					var hourOptions = [];
					var minuteOptions = [];

					for (var hour = 0; hour < 24; hour++) {

						if (
							hour * 60 + 59 < minimum ||
							hour * 60 > maximum
						) {

							continue;

						}

						hourOptions.push(

							E('option', {
								'value': String(hour)
							}, self.pad(hour))

						);

					}

					hourField = E('select', {
						'class': 'cbi-input-select',
						'style': 'width:70px;min-width:0;'
					}, hourOptions);

					hourField.value =
						String(currentHour);

					hourField.addEventListener(
						'change',
						function(ev) {

							var hour =
								Number(ev.target.value);

							var first =
								Math.max(
									minimum,
									hour * 60
								);

							var last =
								Math.min(
									maximum,
									hour * 60 + 59
								);

							var proposed =
								hour * 60 +
								entry.minute % 60;

							entry.minute =
								Math.max(
									first,
									Math.min(last, proposed)
								);

							renderDay();

						}
					);

					for (
						var minute = 0;
						minute < 60;
						minute++
					) {

						var total =
							currentHour * 60 + minute;

						if (
							total < minimum ||
							total > maximum
						) {

							continue;

						}

						minuteOptions.push(

							E('option', {
								'value': String(minute)
							}, self.pad(minute))

						);

					}

					minuteField = E('select', {
						'class': 'cbi-input-select',
						'style': 'width:70px;min-width:0;'
					}, minuteOptions);

					minuteField.value =
						String(currentMinute);

					minuteField.addEventListener(
						'change',
						function(ev) {

							entry.minute =
								Math.floor(
									entry.minute / 60
								) * 60 +
								Number(ev.target.value);

							renderDay();

						}
					);

					deleteField = E('button', {
						'class': 'btn cbi-button-negative',

						'click': function() {

							entries.splice(index, 1);

							renderDay();

						}

					}, _('Delete'));

				}

				table.appendChild(

					E('tr', {
						'class': 'tr'
					}, [

						E('td', {
							'class': 'td',
							'style': 'width:80px;'
						}, [ hourField ]),

						E('td', {
							'class': 'td',
							'style': 'width:80px;'
						}, [ minuteField ]),

						E('td', {
							'class': 'td'
						}, [ profileField ]),

						E('td', {
							'class': 'td'
						}, [ deleteField ])

					])

				);

			});

			// Fixed end of day.

			table.appendChild(

				E('tr', {
					'class': 'tr'
				}, [

					E('td', {
						'class': 'td'
					}, E('strong', {}, '24')),

					E('td', {
						'class': 'td'
					}, E('strong', {}, '00')),

					E('td', {
						'class': 'td'
					}, _('End of day')),

					E('td', {
						'class': 'td'
					})

				])

			);

			dom.content(tableContainer, table);

			addButton.disabled =
				entries[entries.length - 1].minute >= 1439;

		}

		container.appendChild(dayContainer);

		container.appendChild(tableContainer);

		container.appendChild(

			E('div', {
				'style': 'margin:12px 0;'
			}, [ addButton ])

		);

		updateDayButtons();

		renderDay();

		return container;

	},

	renderOverride: function(network, profiles) {

		var self = this;

		var state = this.networkStates[network.id];

		var profileField = this.profileSelector(
			profiles,
			'full'
		);

		var durationField = E('input', {
			'type': 'number',
			'class': 'cbi-input-text',
			'min': '1',
			'max': '10080',
			'step': '1',
			'value': '30',
			'style': 'width:100px;min-width:0;'
		});

		var overrideStatus = E('strong', {},
			_('Loading...')
		);

		var overrideProfile = E('strong', {}, '');

		var remainingField = E('strong', {
			'style': 'font-variant-numeric:tabular-nums;'
		}, '00:00:00');

		var errorBox = E('div', {
			'class': 'alert-message error',
			'style': 'display:none;margin-top:8px;'
		});

		var progressBox = this.createProgressIndicator();

		var pendingInfo = E('div', {
			'style': 'display:none;margin:8px 0;color:#b7791f;'
		});

		var activeInfo = E('div', {
			'style': 'display:none;margin:8px 0;'
		}, [

			_('Override profile'),

			': ',

			overrideProfile,

			' | ',

			_('Remaining time'),

			': ',

			remainingField

		]);

		function setBusy(busy) {

			state.busy = busy;

			activateButton.disabled =
				busy || state.overrideActive || state.expiryPending;

			cancelButton.disabled =
				busy || !state.overrideActive || state.expiryPending;

			profileField.disabled =
				busy || state.overrideActive || state.expiryPending;

			durationField.disabled =
				busy || state.overrideActive || state.expiryPending;

			activateButton.style.display = busy ? 'none' : '';
			cancelButton.style.display = busy ? 'none' : '';
			progressBox.style.display = busy ? 'block' : 'none';

		}

		function showOverrideError(error) {

			dom.content(
				errorBox,
				String(error.message || error)
			);

			errorBox.style.display = '';
			errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

		}

		function executeOverride(request) {

			errorBox.style.display = 'none';

			setBusy(true);

			return request()

				.then(function(result) {

					self.checkResult(result);

				})

				.catch(function(error) {

					showOverrideError(error);

				})

				.then(function() {

					return self.refreshCurrentAfterAction();

				})

				.catch(function(error) {

					showOverrideError(error);

				})

				.finally(function() {

					setBusy(false);

				});

		}

		var activateButton = E('button', {
			'class': 'btn cbi-button-positive',

			'click': function() {

				var profile = profileField.value;

				var duration =
					Number(durationField.value);

				errorBox.style.display = 'none';

				if (
					!Number.isInteger(duration) ||
					duration < 1 ||
					duration > 10080
				) {

					showOverrideError(
						_('Duration must be between 1 and 10080 minutes.')
					);

					return;

				}

				return executeOverride(function() {

					return callOverride(
						network.id,
						profile,
						duration
					);

				});

			}

		}, _('Activate'));

		var cancelButton = E('button', {
			'class': 'btn cbi-button-negative',

			'click': function() {

				return executeOverride(function() {

					return callCancelOverride(network.id);

				});

			}

		}, _('Cancel override'));

		state.overrideActive = false;
		state.expiryPending = false;
		state.expiryRefreshRequested = false;
		state.remaining = 0;
		state.receivedAt = performance.now();
		state.busy = false;

		state.overrideStatusField = overrideStatus;
		state.overrideProfileField = overrideProfile;
		state.remainingField = remainingField;
		state.activeInfo = activeInfo;
		state.pendingInfo = pendingInfo;

		state.activateButton = activateButton;
		state.cancelButton = cancelButton;
		state.profileSelector = profileField;
		state.durationInput = durationField;

		activateButton.disabled = true;
		cancelButton.disabled = true;

		return E('div', {
			'style': 'margin:16px 0;padding-top:12px;border-top:1px solid #aaa;'
		}, [

			E('h3', {}, _('Temporary override')),

			E('div', {
				'style': 'margin:8px 0;'
			}, [

				_('Status'),

				': ',

				overrideStatus

			]),

			activeInfo,

			E('div', {
				'style': 'display:flex;align-items:center;gap:12px;flex-wrap:wrap;margin:12px 0;'
			}, [

				E('strong', {}, _('Access profile')),

				profileField,

				E('strong', {}, _('Duration (minutes)')),

				durationField,

				activateButton,

				cancelButton,

				progressBox

			]),

			E('div', {
				'class': 'cbi-map-descr'
			}, _('Automatically return to the weekly schedule when the override expires.')),

			pendingInfo,

			errorBox

		]);

	},

	validateSchedule: function(schedule, profiles) {

		var validProfiles = profiles.map(function(profile) {

			return profile.id;

		});

		for (var i = 0; i < DAYS.length; i++) {

			var entries = schedule[DAYS[i]];

			if (!entries.length || entries[0].minute !== 0) {

				return false;

			}

			var previous = -1;

			for (var j = 0; j < entries.length; j++) {

				var entry = entries[j];

				if (
					!Number.isInteger(entry.minute) ||
					entry.minute < 0 ||
					entry.minute > 1439 ||
					entry.minute <= previous ||
					validProfiles.indexOf(entry.profile) === -1
				) {

					return false;

				}

				previous = entry.minute;

			}

		}

		return true;

	},

	serializeSchedule: function(schedule) {

		return DAYS.map(function(day) {

			return schedule[day].map(function(entry) {

				return entry.minute + ':' + entry.profile;

			}).join(' ');

		});

	},

	renderNetworkEditor: function(
		network,
		details,
		scheduleData,
		profiles,
		radios,
		current
	) {

		var self = this;

		var schedule = this.normalizeSchedule(
			scheduleData.schedule
		);

		var heading = E('h3', {}, network.ssid);

		var ssid = E('input', {
			'type': 'text',
			'class': 'cbi-input-text',
			'maxlength': '32',
			'value': details.ssid,
			'style': 'width:140px;min-width:0;'
		});

		var password = this.createPasswordField(
			details.password
		);

		var radioFields = this.createRadioInputs(
			radios,
			details.radios || []
		);

		var status = E('strong', {
			'style': network.wifi
				? 'color:#27863c;'
				: 'color:#c0392b;'
		}, network.wifi
			? _('Enabled')
			: _('Disabled'));

		var activeProfile = E('strong', {},

			this.profileNameById(
				profiles,
				network.profile
			)

		);

		this.networkStates[network.id] = {

			profiles: profiles,

			wifiStatus: status,

			activeProfileField: activeProfile

		};

		var overrideBlock = this.renderOverride(
			network,
			profiles
		);

		if (current)
			this.updateCurrentState(current);

		var deleteButton = E('button', {
			'class': 'btn cbi-button-negative',

			'click': function() {

				self.deleteNetwork(network);

			}

		}, _('Delete'));

		var errorBox = E('div', {
			'class': 'alert-message error',
			'style': 'display:none;'
		});

		var successBox = E('div', {
			'class': 'alert-message',
			'style': 'display:none;background:#e8f5e9;color:#216b32;border:1px solid #a5d6a7;'
		});

		var progressBox = this.createProgressIndicator();

		var modifyButton = E('button', {
			'class': 'btn cbi-button-positive',

			'click': function() {

				self.clearMessage();

				errorBox.style.display = 'none';
				successBox.style.display = 'none';

				var name = ssid.value.trim();

				var key = password.input.value;

				var selected =
					self.selectedRadios(
						radioFields.inputs
					);

				var error = self.validateNetwork(
					name,
					key,
					selected
				);

				if (error) {

					dom.content(errorBox, error);

					errorBox.style.display = '';
					errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

					return;

				}

				if (!self.validateSchedule(schedule, profiles)) {

					dom.content(
						errorBox,
						_('Invalid weekly schedule.')
					);

					errorBox.style.display = '';
					errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

					return;

				}

				var args = [

					network.id,

					name,

					key,

					selected.join(' ')

				].concat(

					self.serializeSchedule(schedule)

				);

				modifyButton.disabled = true;
				deleteButton.disabled = true;
				modifyButton.style.display = 'none';
				progressBox.style.display = 'block';

				return callModify.apply(null, args)

					.then(function(result) {

						self.checkResult(result);

						network.ssid = name;

						dom.content(heading, name);

						return self.refreshCurrentAfterAction();

					})

					.then(function() {

						dom.content(
							successBox,
							_('Network and schedule modified successfully.')
						);

						successBox.style.display = '';

					})

					.catch(function(error) {

						if (errorBox.isConnected) {

							dom.content(
								errorBox,
								String(error.message || error)
							);

							errorBox.style.display = '';
							errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });

						} else {

							self.showError(error);

						}

					})

					.finally(function() {

						modifyButton.disabled = false;
						deleteButton.disabled = false;
						progressBox.style.display = 'none';
						modifyButton.style.display = '';

					});

			}

		}, _('Modify'));

		return E('div', {
			'class': 'cbi-section',
			'style': 'margin-bottom:24px;padding-bottom:16px;border-bottom:1px solid #999;'
		}, [

			heading,

			E('table', {
				'class': 'table'
			}, [

				E('tr', {
					'class': 'tr table-titles'
				}, [

					E('th', {
						'class': 'th'
					}, _('SSID')),

					E('th', {
						'class': 'th'
					}, _('Password')),

					E('th', {
						'class': 'th'
					}, _('IP address')),

					E('th', {
						'class': 'th'
					}, _('Wi-Fi status')),

					E('th', {
						'class': 'th'
					}, _('Active profile')),

					E('th', {
						'class': 'th'
					}, _('Actions'))

				]),

				E('tr', {
					'class': 'tr'
				}, [

					E('td', {
						'class': 'td'
					}, [ ssid ]),

					E('td', {
						'class': 'td'
					}, [ password.container ]),

					E('td', {
						'class': 'td'
					}, network.ipaddr + '/24'),

					E('td', {
						'class': 'td'
					}, [ status ]),

					E('td', {
						'class': 'td'
					}, [ activeProfile ]),

					E('td', {
						'class': 'td'
					}, [ deleteButton ])

				])

			]),

			E('div', {
				'style': 'display:flex;align-items:center;gap:16px;margin:12px 0;flex-wrap:wrap;'
			}, [

				E('strong', {}, _('Frequency bands')),

				radioFields.container

			]),

			E('h3', {}, _('Weekly schedule')),

			this.renderSchedule(
				schedule,
				profiles
			),

			overrideBlock,

			errorBox,

			successBox,

			E('div', {
				'class': 'right',
				'style': 'margin-top:16px;'
			}, [

				progressBox,

				modifyButton

			])

		]);

	},

	openNetwork: function(
		network,
		profiles,
		radios,
		editorContainer,
		current
	) {

		var self = this;

		dom.content(editorContainer, [

			E('p', {
				'class': 'spinning'
			}, _('Loading network settings...'))

		]);

		return Promise.all([

			callDetails(network.id),

			callSchedule(network.id)

		])

			.then(function(data) {

				var details = data[0];
				var schedule = data[1];

				if (!details || !details.id) {

					throw new Error(
						details && details.message
							? details.message
							: _('Failed to get network details')
					);

				}

				if (!schedule || !schedule.schedule) {

					throw new Error(
						schedule && schedule.message
							? schedule.message
							: _('Failed to get weekly schedule')
					);

				}

				dom.content(

					editorContainer,

					self.renderNetworkEditor(
						network,
						details,
						schedule,
						profiles,
						radios,
						current
					)

				);

			})

			.catch(function(error) {

				dom.content(editorContainer, [

					E('h3', {}, network.ssid),

					E('div', {
						'class': 'alert-message error'
					}, String(error.message || error))

				]);

			});

	},

	renderProfiles: function(profiles) {
		var self = this;
		var container = E('div', { 'class': 'cbi-section', 'style': 'margin-top:24px;' });
		var table = E('table', { 'class': 'table' }, [
			E('tr', { 'class': 'tr table-titles' }, [
				_('Profile name'), _('Wi-Fi'), _('Internet'), _('LAN'), _('URL filtering'), _('Port filtering'), _('Actions')
			].map(function(label) { return E('th', { 'class': 'th' }, label); }))
		]);
		function modeName(mode) {
			return mode === 'blacklist' ? _('Blacklist') : mode === 'whitelist' ? _('Whitelist') : _('None');
		}
		profiles.forEach(function(profile) {
			var edit = E('button', { 'type': 'button', 'class': 'btn cbi-button-action', 'click': function() {
				self.editProfile(profile);
			}}, _('Modify'));
			var actions = [edit];
			if (!profile.builtin) {
				var remove = E('button', { 'type': 'button', 'class': 'btn cbi-button-negative', 'click': function() {
					self.deleteProfile(profile);
				}}, _('Delete'));
				remove.disabled = !!profile.in_use;
				actions.push(' ', remove);
			}
			var name = self.profileName(profile);
			if (profile.builtin) name += ' (' + _('Built-in') + ')';
			else if (profile.in_use) name += ' (' + _('In use') + ')';
			table.appendChild(E('tr', { 'class': 'tr' }, [
				name, profile.wifi ? _('Enabled') : _('Disabled'),
				profile.internet === 'all' ? _('Enabled') : _('Disabled'),
				profile.lan === 'all' ? _('Enabled') : _('Disabled'),
				modeName(profile.url_filter), modeName(profile.port_filter), actions
			].map(function(value) { return E('td', { 'class': 'td' }, value); })));
		});
		container.appendChild(E('h2', {}, _('Access profiles')));
		container.appendChild(E('p', { 'class': 'cbi-map-descr' }, _('All profiles can be modified. Built-in profiles and profiles in use cannot be deleted.')));
		container.appendChild(E('div', { 'style': 'overflow-x:auto;' }, [table]));
		container.appendChild(E('button', { 'type': 'button', 'class': 'btn cbi-button-positive', 'style': 'margin-top:12px;', 'click': function() {
			self.editProfile(null);
		}}, _('Create profile')));
		return container;
	},

	editProfile: function(profile) {
		var self = this;
		var existing = !!profile;
		profile = profile || { name: '', wifi: true, internet: 'all', lan: 'none', url_filter: 'none', url_list: [], port_filter: 'none', port_list: [] };
		var name = E('input', { 'type': 'text', 'class': 'cbi-input-text', 'maxlength': '64', 'value': profile.name || '' });
		function selector(options, value) {
			var field = E('select', { 'class': 'cbi-input-select' }, options.map(function(option) {
				return E('option', { 'value': option[0] }, option[1]);
			}));
			field.value = value;
			return field;
		}
		function field(label, input) {
			return E('label', { 'style': 'display:flex;flex-direction:column;gap:4px;min-width:120px;' }, [E('strong', {}, label), input]);
		}
		function block(title, children) {
			return E('div', { 'style': 'border-top:1px solid #aaa;padding:12px 0;margin-top:8px;' }, [E('h3', {}, title)].concat(children));
		}
		var flex = { 'style': 'display:flex;gap:12px;flex-wrap:wrap;align-items:flex-end;' };
		var wifi = selector([['1', _('Enabled')], ['0', _('Disabled')]], profile.wifi ? '1' : '0');
		var accessOptions = [['all', _('Enabled')], ['none', _('Disabled')]];
		var internet = selector(accessOptions, profile.internet || 'none');
		var lan = selector(accessOptions, profile.lan || 'none');
		var modes = [['none', _('None')], ['blacklist', _('Blacklist')], ['whitelist', _('Whitelist')]];
		var urlMode = selector(modes, profile.url_filter || 'none');
		var portMode = selector(modes, profile.port_filter || 'none');
		var domains = E('textarea', { 'class': 'cbi-input-textarea', 'rows': '5', 'style': 'width:100%;box-sizing:border-box;', 'placeholder': 'example.com\nyoutube.com' });
		domains.value = (profile.url_list || []).join('\n');
		var domainBox = E('div', { 'style': 'margin-top:8px;' }, [field(_('Domains (one per line)'), domains)]);
		var rows = [];
		var portRows = E('div', {});
		function addPort(value) {
			var parts = (value || 'internet:tcp:').split(':');
			var destination = selector([['router', _('Router')], ['lan', _('LAN')], ['internet', _('Internet')]], parts[0]);
			var protocol = selector([['tcp', 'TCP'], ['udp', 'UDP'], ['both', _('TCP and UDP')]], parts[1]);
			var ports = E('input', { 'type': 'text', 'class': 'cbi-input-text', 'value': parts[2] || '', 'placeholder': '443 / 8000-8100', 'style': 'width:140px;' });
			var row = { destination: destination, protocol: protocol, ports: ports };
			var remove = E('button', { 'type': 'button', 'class': 'btn cbi-button-negative', 'click': function() {
				rows.splice(rows.indexOf(row), 1);
				row.element.remove();
			}}, _('Delete'));
			row.element = E('div', { 'style': 'display:flex;gap:8px;align-items:flex-end;flex-wrap:wrap;margin:8px 0;' }, [
				field(_('Destination'), destination), field(_('Protocol'), protocol), field(_('Port or range'), ports), remove
			]);
			rows.push(row);
			portRows.appendChild(row.element);
		}
		(profile.port_list || []).forEach(addPort);
		var add = E('button', { 'type': 'button', 'class': 'btn cbi-button-positive', 'click': function() { addPort(); } }, _('Add port rule'));
		var portBox = E('div', { 'style': 'margin-top:8px;' }, [portRows, add]);
		function updateModes() {
			domainBox.style.display = urlMode.value === 'none' ? 'none' : '';
			portBox.style.display = portMode.value === 'none' ? 'none' : '';
		}
		urlMode.addEventListener('change', updateModes);
		portMode.addEventListener('change', updateModes);
		updateModes();
		var errorBox = E('div', { 'class': 'alert-message error', 'style': 'display:none;margin:8px 0;' });
		var progressBox = this.createProgressIndicator();
		function showError(error) {
			dom.content(errorBox, String(error.message || error));
			errorBox.style.display = '';
			errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });
		}
		var cancel = E('button', { 'type': 'button', 'class': 'btn', 'click': function() { ui.hideModal(); } }, _('Cancel'));
		var save = E('button', { 'type': 'button', 'class': 'btn cbi-button-positive', 'click': function() {
			errorBox.style.display = 'none';
			var title = name.value.trim();
			if (!title || new TextEncoder().encode(title).length > 64 || /[\x00-\x1f\x7f]/.test(title)) {
				showError(_('Enter a valid profile name of up to 64 bytes.')); return;
			}
			var domainList = urlMode.value === 'none' ? [] : domains.value.trim().split(/\s+/).filter(Boolean);
			if (domainList.some(function(d) {
				return d.length > 253 || d.indexOf('.') < 0 || !d.split('.').every(function(label) {
					return /^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$/.test(label);
				});
			})) { showError(_('Enter domain names without URL schemes or paths.')); return; }
			var portList = [];
			if (portMode.value !== 'none') {
				for (var i = 0; i < rows.length; i++) {
					var row = rows[i], value = row.ports.value.trim();
					var match = /^([1-9][0-9]{0,4})(?:-([1-9][0-9]{0,4}))?$/.exec(value);
					if (!match || Number(match[1]) > 65535 || (match[2] && (Number(match[2]) > 65535 || Number(match[2]) < Number(match[1])))) {
						showError(_('Enter a valid port or ascending port range (1-65535).')); return;
					}
					portList.push(row.destination.value + ':' + row.protocol.value + ':' + value);
				}
			}
			var args = [title, Number(wifi.value), internet.value, lan.value, urlMode.value, domainList.join(' '), portMode.value, portList.join(' ')];
			save.disabled = cancel.disabled = true;
			buttons.style.display = 'none';
			progressBox.style.display = 'block';
			return (existing ? callProfileModify.apply(null, [profile.id].concat(args)) : callProfileCreate.apply(null, args))
				.then(function(result) { self.checkResult(result); ui.hideModal(); return self.refreshProfiles(); })
				.then(function() { self.showSuccess(_('Profile saved successfully.')); })
				.catch(function(error) { if (errorBox.isConnected) showError(error); else self.showError(error); })
				.finally(function() {
					progressBox.style.display = 'none';
					buttons.style.display = '';
					save.disabled = cancel.disabled = false;
				});
		}}, existing ? _('Modify') : _('Create profile'));
		var buttons = E('span', {}, [cancel, ' ', save]);
		ui.showModal(existing ? self.profileName(profile) : _('Create profile'), [
			block(_('General settings'), [E('div', flex, [field(_('Profile name'), name), field(_('Wi-Fi'), wifi), field(_('Internet'), internet), field(_('LAN'), lan)])]),
			block(_('URL filtering'), [field(_('Filtering mode'), urlMode), domainBox, E('p', { 'class': 'cbi-map-descr' }, _('DNS domain filtering includes subdomains. Encrypted DNS and direct IP access may bypass it.'))]),
			block(_('Port filtering'), [field(_('Filtering mode'), portMode), portBox, E('p', { 'class': 'cbi-map-descr' }, _('Whitelist allows only listed ports, including explicit exceptions to Internet or LAN restrictions. Blacklist subtracts from general access. Router administration remains blocked.'))]),
			existing && profile.in_use ? E('p', { 'class': 'cbi-map-descr' }, _('Changes to active profiles are applied to all affected networks and may briefly interrupt connectivity.')) : E('span', {}),
			(profile.id === 'full' || profile.id === 'domoticz') ? E('p', {}, _('Legacy Domoticz access may still apply unless port whitelist mode is selected.')) : E('span', {}),
			errorBox,
			E('div', { 'class': 'right' }, [progressBox, buttons])
		]);
	},

	deleteProfile: function(profile) {
		var self = this;
		var progressBox = this.createProgressIndicator();
		var errorBox = E('div', { 'class': 'alert-message error', 'style': 'display:none;margin:8px 0;' });
		var cancel = E('button', { 'type': 'button', 'class': 'btn', 'click': function() { ui.hideModal(); } }, _('Cancel'));
		var remove = E('button', { 'type': 'button', 'class': 'btn cbi-button-negative', 'click': function() {
			errorBox.style.display = 'none';
			cancel.disabled = remove.disabled = true;
			buttons.style.display = 'none';
			progressBox.style.display = 'block';
			return callProfileDelete(profile.id).then(function(result) {
				self.checkResult(result); ui.hideModal(); return self.refreshProfiles();
			}).then(function() { self.showSuccess(_('Profile deleted successfully.')); })
			.catch(function(error) {
				if (errorBox.isConnected) {
					dom.content(errorBox, String(error.message || error));
					errorBox.style.display = '';
					errorBox.scrollIntoView({ block: 'nearest', inline: 'nearest' });
				} else {
					self.showError(error);
				}
			})
			.finally(function() {
				progressBox.style.display = 'none';
				buttons.style.display = '';
				cancel.disabled = remove.disabled = false;
			});
		}}, _('Delete'));
		var buttons = E('span', {}, [cancel, ' ', remove]);
		ui.showModal(_('Delete profile'), [E('p', {}, _('Are you sure you want to delete this profile?')), E('p', {}, profile.name), errorBox, E('div', { 'class': 'right' }, [progressBox, buttons])]);
	},

	refreshProfileListIfChanged: function() {
		var self = this;
		return callProfiles().then(function(profiles) {
			if (!Array.isArray(profiles) || !profiles.some(function(p) { return p.id === 'full'; })) throw new Error(_('Failed to load profiles'));
			if (JSON.stringify(self.profiles) === JSON.stringify(profiles)) return;
			self.profiles.splice.apply(self.profiles, [0, self.profiles.length].concat(profiles));
			self.networkContainer.querySelectorAll('select[data-access-profile]').forEach(function(select) {
				var value = select.value;
				var options = profiles.map(function(p) { return E('option', { 'value': p.id }, self.profileName(p)); });
				if (value && !profiles.some(function(p) { return p.id === value; })) options.push(E('option', { 'value': value, 'disabled': true }, self.profileNameById(profiles, value) + ' (' + _('Unavailable') + ')'));
				dom.content(select, options);
				select.value = value;
			});
			dom.content(self.profileContainer, self.renderProfiles(self.profiles));
		});
	},

	refreshProfiles: function() {
		var self = this;
		return this.refreshProfileListIfChanged().then(function() { return self.refreshCurrentAfterAction(); });
	},

	renderContent: function(data) {

		var self = this;

		var networks = data[0] || [];
		var profiles = data[1] || [];
		var radios = data[2] || [];
		var currentNetworks = data[3] || [];

		this.profiles = profiles;
		this.profileContainer = E('div', {}, [this.renderProfiles(profiles)]);
		this.networkStates = {};

		this.networkContainer = E('div', {});

		var networkContainer = this.networkContainer;

		if (!networks.length) {

			networkContainer.appendChild(

				E('p', {},
					_('No Managed Wi-Fi networks configured.')
				)

			);

		}

		// Display every network independently.

		networks.forEach(function(network) {

			var editorContainer = E('div', {
				'id': 'kids-editor-' + network.id
			});

			var current = currentNetworks.find(
				function(item) {

					return item.id === network.id;

				}
			);

			networkContainer.appendChild(
				editorContainer
			);

			self.openNetwork(
				network,
				profiles,
				radios,
				editorContainer,
				current
			);

		});

		// Create button below all configured networks.

		var createButton = E('button', {
			'class': 'btn cbi-button-positive',

			'click': function() {

				self.createNetwork(radios);

			}

		}, _('Create network'));

		createButton.disabled = !radios.length;

		return E('div', {}, [

			networkContainer,

			E('div', {
				'class': 'cbi-section',
				'style': 'margin-top:16px;margin-bottom:16px;'
			}, [

				createButton

			]),

			this.profileContainer

		]);

	},

	render: function(data) {

		var self = this;

		this.messageContainer = E('div', {});

		this.container = E('div', {}, [

			this.renderContent(data)

		]);

		if (this.statusPoll)
			poll.remove(this.statusPoll);

		if (this.countdownTimer != null)
			clearInterval(this.countdownTimer);

		this.statusPoll = function() {

			if (!self.container.isConnected) {

				poll.remove(self.statusPoll);

				return Promise.resolve();

			}

			return self.refreshProfileListIfChanged()

				.then(function() {
					return self.refreshCurrent();
				})

				.catch(function(error) {

					console.error(
						'Network+ Managed Wi-Fi status:',
						error
					);

				});

		};

		// Keep the local countdown independent of the LuCI RPC poll queue.
		var countdownContainer = this.container;
		var countdownTimer = setInterval(function() {

			if (!countdownContainer.isConnected || self.container !== countdownContainer) {

				clearInterval(countdownTimer);
				if (self.countdownTimer === countdownTimer)
					self.countdownTimer = null;

				return;

			}

			self.updateCountdowns();

		}, 1000);
		this.countdownTimer = countdownTimer;

		poll.add(this.statusPoll, 5);

		return E('div', {}, [

			this.messageContainer,

			E('h2', {}, _('Managed Wi-Fi')),

			E('div', {
				'class': 'cbi-map-descr'
			}, _('Manage separate Wi-Fi networks with weekly access schedules.')),

			this.container

		]);

	}

});
