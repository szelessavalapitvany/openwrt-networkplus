'use strict';
'require view';
'require rpc';
'require dom';

L.env.rpctimeout = Math.max(L.env.rpctimeout || 20, 120);

var status = rpc.declare({object: 'networkplus-personal', method: 'status', expect: {networks: []}});
var radios = rpc.declare({object: 'networkplus-personal', method: 'radios', expect: {radios: []}});
var details = rpc.declare({object: 'networkplus-personal', method: 'details', params: ['id', 'old_ssid', 'old_radio']});
var create = rpc.declare({object: 'networkplus-personal', method: 'create', params: ['ssid', 'password', 'encryption', 'radios', 'enabled'], nobatch: true});
var modify = rpc.declare({object: 'networkplus-personal', method: 'group_modify', params: ['id', 'ssid', 'password', 'encryption', 'enabled', 'old_ssid', 'old_radio', 'radios', 'members'], nobatch: true});
var remove = rpc.declare({object: 'networkplus-personal', method: 'group_delete', params: ['id', 'old_ssid', 'old_radio', 'members'], nobatch: true});

function check(result) {
	if (!result || !result.success)
		throw new Error(result && result.message || _('Operation failed'));
	return result;
}

function bandName(band) {
	return ({'2g': '2.4 GHz', '5g': '5 GHz', '6g': '6 GHz'})[band] || band;
}

function encryptionName(value) {
	return ({none: _('Open network'), psk2: 'WPA2-PSK', 'psk-mixed': 'WPA/WPA2-PSK', sae: 'WPA3-SAE', 'sae-mixed': 'WPA2/WPA3'})[value] || value;
}

function errorField() {
	return E('div', {'class': 'alert-message error', 'style': 'display:none;margin:8px 0;', 'role': 'alert'});
}

function showError(field, error) {
	dom.content(field, String(error.message || error));
	field.style.display = '';
	field.scrollIntoView({block: 'nearest'});
}

function progress() {
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><circle cx="12" cy="12" r="9" fill="none" stroke="#888" stroke-opacity=".25" stroke-width="3"/><path d="M12 3 A9 9 0 0 1 21 12" fill="none" stroke="#888" stroke-width="3" stroke-linecap="round"><animateTransform attributeName="transform" type="rotate" from="0 12 12" to="360 12 12" dur=".8s" repeatCount="indefinite"/></path></svg>';
	return E('img', {src: 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg), alt: _('Loading...'), role: 'status', style: 'display:none;width:24px;height:24px;margin-left:auto;'});
}

return view.extend({
	handleSave: null,
	handleSaveApply: null,
	handleReset: null,

	load: function() {
		return Promise.all([status(), radios()]).then(function(data) {
			return Promise.all(data[0].map(function(n) {
				return details(n.id, n.ssid, n.radio).then(check).then(function(result) {
					return Object.assign({}, n, {password: result.password || ''});
				});
			})).then(function(items) {
				var groups = new Map();
				items.forEach(function(n) {
					var key = JSON.stringify([n.ssid, n.password, n.encryption, n.enabled]);
					if (!groups.has(key)) groups.set(key, Object.assign({}, n, {members: []}));
					groups.get(key).members.push(n);
				});
				return [Array.from(groups.values()), data[1]];
			});
		});
	},

	refresh: function() {
		var self = this;
		return this.load().then(function(data) {
			dom.content(self.container, self.content(data));
		});
	},

	content: function(data) {
		var self = this, networks = data[0], available = data[1];
		var busy = false, readiness = [];
		var table = E('table', {'class': 'table'});
		var bands = available.map(function(r) { return r.band; });
		bands = ['2g', '5g', '6g'].filter(function(b) { return bands.indexOf(b) >= 0; });
		var columns = 5 + bands.length;
		function cell(value) { return E('td', {'class': 'td'}, value); }
		var headers = [_('SSID'), _('Password')].concat(bands.map(bandName), [_('Enabled'), '', '']);
		table.appendChild(E('tr', {'class': 'tr table-titles'}, headers.map(function(h) { return E('th', {'class': 'th'}, h); })));

		function addRow(network) {
			var existing = !!network, ready = true, supported = !existing || ['none', 'psk2', 'psk-mixed', 'sae', 'sae-mixed'].indexOf(network.encryption) >= 0;
			var ambiguous = existing && new Set(network.members.map(function(m) { return m.radio; })).size !== network.members.length;
			var ssid = E('input', {type: 'text', 'class': 'cbi-input-text', maxlength: 32, value: existing ? network.ssid : '', style: 'width:150px;min-width:0;', placeholder: _('SSID')});
			var key = E('input', {type: 'password', 'class': 'cbi-input-text', maxlength: 63, autocomplete: 'new-password', style: 'width:145px;min-width:0;', placeholder: _('Password')});
			key.value = existing ? network.password : '';
			var show = E('input', {type: 'checkbox', title: _('Show password'), 'aria-label': _('Show password'), change: function(ev) { key.type = ev.target.checked ? 'text' : 'password'; }});
			var enabled = E('input', {type: 'checkbox', 'aria-label': _('Enabled')});
			enabled.checked = !existing || network.enabled;
			var fields = [], error = errorField(), spinner = progress();
			var errRow = E('tr', {'class': 'tr', style: 'display:none;'}, [E('td', {'class': 'td', colspan: columns}, [error])]);
			function report(err) { errRow.style.display = ''; showError(error, err); }
			function clearError() { errRow.style.display = 'none'; error.style.display = 'none'; }
			var bandCells = bands.map(function(band) {
				return cell(available.filter(function(r) { return r.band === band; }).map(function(r) {
					var input = E('input', {type: 'checkbox', title: bandName(band) + (r.disabled ? ' (' + _('Radio disabled') + ')' : ''), 'aria-label': bandName(band)});
					input.checked = existing ? network.members.some(function(m) { return m.radio === r.id; }) : false;
					input.disabled = r.disabled && !input.checked;
					fields.push({radio: r, input: input});
					return input;
				}));
			});
			var del = existing ? E('button', {type: 'button', 'class': 'btn cbi-button-negative'}, _('Delete')) : E('span', {});
			var save = E('button', {type: 'button', 'class': 'btn cbi-button-positive'}, existing ? _('Modify') : _('Create network'));
			var confirmBox = E('span', {style: 'display:none;'}, [E('span', {}, _('Are you sure you want to delete this network?')), ' ', E('button', {type: 'button', 'class': 'btn cbi-button-negative', click: function() { return run(function() { return remove(network.id, network.ssid, network.radio, network.members.map(function(m) { return m.id; }).join(' ')); }); }}, _('Delete')), ' ', E('button', {type: 'button', 'class': 'btn', click: function() { confirmBox.style.display = 'none'; }}, _('Cancel'))]);
			var confirmRow = E('tr', {'class': 'tr', style: 'display:none;'}, [E('td', {'class': 'td', colspan: columns}, [confirmBox])]);
			confirmBox.lastChild.addEventListener('click', function() { confirmRow.style.display = 'none'; });
			function updateReady() { save.disabled = !ready || !supported || ambiguous; if (existing) del.disabled = ambiguous; key.disabled = show.disabled = !ready || !supported; }
			function run(request) {
				if (busy) return;
				clearError();
				var controls = Array.from(table.querySelectorAll('input,button'));
				var disabled = controls.map(function(c) { return c.disabled; });
				busy = true;
				controls.forEach(function(c) { c.disabled = true; });
				del.style.display = save.style.display = 'none';
				confirmRow.style.display = 'none';
				spinner.style.display = 'block';
				return Promise.resolve().then(request).then(check).then(function() { return self.refresh(); }).catch(report).finally(function() {
					busy = false;
					controls.forEach(function(c, i) { c.disabled = disabled[i]; });
					del.style.display = save.style.display = '';
					spinner.style.display = 'none';
					readiness.forEach(function(fn) { fn(); });
				});
			}
			if (existing) del.addEventListener('click', function() { if (!busy) { clearError(); confirmBox.style.display = ''; confirmRow.style.display = ''; } });
			save.addEventListener('click', function() {
				if (!ready || !supported) return;
				return run(function() {
					var name = ssid.value.trim(), secret = key.value;
					var selected = fields.filter(function(f) { return f.input.checked; }).map(function(f) { return f.radio; });
					var mode = existing ? network.encryption : 'psk2';
					if (mode === 'none' && secret) mode = 'psk2';
					if (!existing && selected.some(function(r) { return r.band === '6g'; })) mode = 'sae';
					var length = new TextEncoder().encode(name).length, keyLength = new TextEncoder().encode(secret).length;
					if (!length || length > 32) throw new Error(_('The network name must not exceed 32 bytes.'));
					if (/[\x00-\x1f\x7f]/.test(name + secret)) throw new Error(_('Invalid characters'));
					if (mode !== 'none' && (keyLength < 8 || keyLength > 63)) throw new Error(_('The password must contain between 8 and 63 bytes.'));
					if (!selected.length) throw new Error(_('Please select at least one frequency band.'));
					if (selected.some(function(r) { return r.band === '6g'; }) && mode !== 'sae') throw new Error(_('6 GHz requires WPA3'));
					if (enabled.checked && selected.some(function(r) { return r.disabled; })) throw new Error(_('Selected radio is disabled; enable it in OpenWrt first'));
					return existing ? modify(network.id, name, secret, mode, enabled.checked ? 1 : 0, network.ssid, network.radio, selected.map(function(r) { return r.id; }).join(' '), network.members.map(function(m) { return m.id; }).join(' ')) : create(name, secret, mode, selected.map(function(r) { return r.id; }).join(' '), enabled.checked ? 1 : 0);
				});
			});
			var row = E('tr', {'class': 'tr'}, [cell(ssid), cell(E('span', {style: 'display:inline-flex;align-items:center;gap:4px;'}, [key, E('label', {style: 'display:inline-flex;align-items:center;gap:4px;white-space:nowrap;'}, [show, _('Show password')])]))].concat(bandCells, [cell(enabled), cell(del), cell(E('span', {}, [save, spinner]))]));
			table.appendChild(row);
			table.appendChild(confirmRow);
			table.appendChild(errRow);
			readiness.push(updateReady);
			updateReady();
			if (ambiguous) { report(_('Multiple matching interfaces on one radio')); return; }
			if (!supported) { report(_('Unsupported encryption; use the standard OpenWrt wireless settings.')); return; }
		}
		networks.forEach(addRow);
		addRow(null);
		return E('div', {style: 'overflow-x:auto;'}, [table]);
	},

	render: function(data) {
		this.container = E('div', {}, [this.content(data)]);
		return E('div', {}, [E('h2', {}, _('Personal Wi-Fi')), E('p', {'class': 'cbi-map-descr'}, _('Create and manage Wi-Fi access points connected to the LAN network.')), E('p', {'class': 'cbi-map-descr'}, _('Applying changes may briefly interrupt Wi-Fi connectivity.')), this.container]);
	}
});
