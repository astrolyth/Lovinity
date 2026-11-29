// Minimal runtime for the app's design screens (*.dc.html): renders the <x-dc> template
// with the screen's own Component logic so each screen runs exactly as designed.
// Supports {{path}} holes, <sc-for list as>, <sc-if value>, on* event attributes,
// setState, componentDidMount/WillUnmount. DOM is patched in place, so entrance
// animations and scroll positions survive state changes.
(function () {
  class DCLogic {
    constructor(props) { this.props = props || {}; this.state = {}; }
    setState(p) {
      const next = typeof p === 'function' ? p(this.state) : p;
      if (next) Object.assign(this.state, next);
      if (this.__render && !this.__queued) { this.__queued = true; queueMicrotask(() => { this.__queued = false; this.__render(); }); }
    }
  }
  window.DCLogic = DCLogic;

  const HOLE = /\{\{\s*([^}]+?)\s*\}\}/g;
  function lookup(expr, scope) {
    if (expr === 'true') return true;
    if (expr === 'false') return false;
    if (expr === 'null') return null;
    if (/^-?\d+(\.\d+)?$/.test(expr)) return +expr;
    if (/^'.*'$/.test(expr)) return expr.slice(1, -1);
    let v = scope;
    for (const k of expr.split('.')) { if (v == null) return undefined; v = v[k]; }
    return v;
  }
  function whole(str) { const m = /^\s*\{\{\s*([^}]+?)\s*\}\}\s*$/.exec(str || ''); return m ? m[1] : null; }
  const interp = (str, scope) => str.replace(HOLE, (_, e) => { const v = lookup(e, scope); return v == null || v === false ? '' : String(v); });
  const BOOL = new Set(['disabled', 'checked', 'hidden', 'selected', 'readonly', 'required', 'open', 'autofocus']);
  const EVT = { onclick: 'click', onchange: 'input', oninput: 'input', onblur: 'blur', onkeydown: 'keydown', onsubmit: 'submit', oncontextmenu: 'contextmenu', onanimationend: 'animationend',
    onpointerdown: 'pointerdown', onpointermove: 'pointermove', onpointerup: 'pointerup', onpointercancel: 'pointercancel', onpointerleave: 'pointerleave' };

  // Build a fresh (unattached) DOM tree from the template for the given scope.
  function build(tpl, scope, out) {
    for (const n of tpl.childNodes) {
      if (n.nodeType === 3) { out.appendChild(document.createTextNode(interp(n.nodeValue, scope))); continue; }
      if (n.nodeType !== 1) continue;
      const tag = n.tagName.toLowerCase();
      if (tag === 'sc-for') {
        const list = lookup(whole(n.getAttribute('list')) || '', scope) || [];
        const as = n.getAttribute('as') || 'item';
        list.forEach((item, i) => build(n, Object.assign(Object.create(scope), { [as]: item, $index: i }), out));
        continue;
      }
      if (tag === 'sc-if') { if (lookup(whole(n.getAttribute('value')) || 'false', scope)) build(n, scope, out); continue; }
      const el = n.namespaceURI === 'http://www.w3.org/2000/svg' ? document.createElementNS(n.namespaceURI, n.tagName) : document.createElement(n.tagName);
      el.__h = {};
      for (const a of n.attributes) {
        const name = a.name.toLowerCase();
        if (EVT[name]) { const f = lookup(whole(a.value) || '', scope); if (typeof f === 'function') el.__h[EVT[name]] = f; continue; }
        const w = whole(a.value);
        const v = w ? lookup(w, scope) : interp(a.value, scope);
        if (w && (v == null || (v === false && BOOL.has(name)))) continue;
        if (name === 'value' && (tag === 'input' || tag === 'textarea')) el.__value = v == null ? '' : String(v);
        el.setAttribute(a.name, v === true && BOOL.has(name) ? '' : String(v));
      }
      if (tag === 'textarea' && n.textContent.includes('{{')) el.__value = interp(n.textContent, scope);
      else build(n, scope, el);
      out.appendChild(el);
    }
    return out;
  }

  function bind(el) {
    if (!el.__bound) el.__bound = {};
    for (const type of Object.keys(el.__h || {})) {
      if (el.__bound[type]) continue;
      el.__bound[type] = true;
      el.addEventListener(type, (e) => { const f = el.__h && el.__h[type]; if (f) { if (type === 'submit' || type === 'contextmenu') e.preventDefault(); f(e); } });
    }
  }

  // Patch `cur` children to match `next` children.
  function patch(cur, next) {
    const a = [...cur.childNodes], b = [...next.childNodes];
    for (let i = 0; i < b.length; i++) {
      const x = a[i], y = b[i];
      if (!x) { cur.appendChild(y); mount(y); continue; }
      if (x.nodeType !== y.nodeType || (x.nodeType === 1 && x.tagName !== y.tagName)) { cur.replaceChild(y, x); mount(y); continue; }
      if (x.nodeType === 3) { if (x.nodeValue !== y.nodeValue) x.nodeValue = y.nodeValue; continue; }
      for (const at of [...x.attributes]) if (!y.hasAttribute(at.name)) x.removeAttribute(at.name);
      for (const at of y.attributes) if (x.getAttribute(at.name) !== at.value) x.setAttribute(at.name, at.value);
      x.__h = y.__h; bind(x);
      if (y.__value != null && x.value !== y.__value) x.value = y.__value;
      patch(x, y);
    }
    for (let i = b.length; i < a.length; i++) a[i].remove();
  }
  function mount(node) {
    if (node.nodeType !== 1) return;
    bind(node);
    if (node.__value != null) node.value = node.__value;
    node.querySelectorAll('*').forEach((c) => { bind(c); if (c.__value != null) c.value = c.__value; });
  }

  function start() {
    const host = document.querySelector('x-dc');
    if (!host) return;
    const helmet = host.querySelector('helmet');
    if (helmet) { [...helmet.childNodes].forEach((c) => document.head.appendChild(c)); helmet.remove(); }
    const tpl = document.createElement('div');
    [...host.childNodes].forEach((c) => tpl.appendChild(c));
    const code = document.querySelector('script[data-dc-script]');
    const Component = code ? new Function('DCLogic', code.textContent + '\n;return Component;')(DCLogic) : class extends DCLogic { renderVals() { return {}; } };
    const inst = new Component({});
    inst.__render = () => patch(host, build(tpl, inst.renderVals(), document.createElement('div')));
    const first = build(tpl, inst.renderVals(), document.createDocumentFragment());
    host.appendChild(first);
    mount(host);
    if (inst.componentDidMount) inst.componentDidMount();
    addEventListener('pagehide', () => inst.componentWillUnmount && inst.componentWillUnmount());
  }
  document.readyState === 'loading' ? document.addEventListener('DOMContentLoaded', start) : start();
})();
