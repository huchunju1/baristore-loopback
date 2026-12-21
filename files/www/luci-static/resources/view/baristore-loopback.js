'use strict';
'require view';
'require form';

return view.extend({
	render: function() {
		var m, s, o;

		m = new form.Map('baristore-loopback', _('BariStore 回环'),
			_('不用 LocalDevVPN，经 Tailscale + Loon 给 BariStore/SideStore 做续签回环。前提：本机已加入 tailnet 并广播 10.7.0.1/32 且在 Tailscale 管理后台批准；手机 Loon 节点开 allow-inbound、accept-routes 并设置 peer-passthrough-ports="49152-65535"（Loon 3.5.5+），装回环插件。'));

		s = m.section(form.NamedSection, 'main', 'loopback', _('基本设置'));
		s.anonymous = true;

		o = s.option(form.Flag, 'enabled', _('启用'));
		o.rmempty = false;

		o = s.option(form.Value, 'loopback_ip', _('回环 IP'));
		o.datatype = 'ip4addr';
		o.default = '10.7.0.1';
		o.rmempty = false;

		o = s.option(form.Value, 'ts_iface', _('Tailscale 网卡'));
		o.default = 'tailscale0';
		o.rmempty = false;

		s = m.section(form.NamedSection, 'official', 'reflect', _('官方 Tailscale 节点（出门反射）'),
			_('官方 Tailscale App 里手机的 100.x 地址，可多个。'));
		s.anonymous = true;

		o = s.option(form.DynamicList, 'ts_ip', _('官方节点 IP'));
		o.datatype = 'ip4addr';
		o.placeholder = '100.x.x.x';

		[ [ 'iphone', 'iPhone' ], [ 'ipad', 'iPad' ] ].forEach(function(dev) {
			s = m.section(form.NamedSection, dev[0], 'device',
				dev[1] + _(' 的 Loon Tailscale 节点'),
				_('Loon 里 Tailscale 节点在 tailnet 的 100.x 地址（不是代理节点 IP），在路由器上 tailscale status 里看。可多个，空格分隔的旧节点也填这里。'));
			s.anonymous = true;

			o = s.option(form.DynamicList, 'ts_ip', _('Loon Tailscale 节点 IP'));
			o.datatype = 'ip4addr';
			o.placeholder = '100.x.x.x';

			o = s.option(form.Value, 'lan_ip', _('局域网 IP（旧模式，可选）'),
				_('留空为新模式：DNAT 回节点自身，在家出门都能刷。填了则走旧的局域网转发（只在家成立）。'));
			o.datatype = 'ip4addr';
			o.rmempty = true;
		});

		return m.render();
	}
});
