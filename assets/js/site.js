(function () {
  var root = document.documentElement;
  root.classList.add('js');
  var still = matchMedia('(prefers-reduced-motion: reduce)');

  /* Header and menu */
  var bar = document.querySelector('.bar'), menu = document.querySelector('.menu'), nav = document.getElementById('nav');
  function openMenu(on) { nav.classList.toggle('open', on); menu.setAttribute('aria-expanded', on); menu.textContent = on ? 'Close' : 'Menu'; }
  menu.addEventListener('click', function () { openMenu(!nav.classList.contains('open')); });
  nav.addEventListener('click', function (e) { if (e.target.closest('a')) openMenu(false); });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && nav.classList.contains('open')) { openMenu(false); menu.focus(); } });
  function stuck() { bar.classList.toggle('stuck', scrollY > 8); }
  addEventListener('scroll', stuck, { passive: true }); stuck();
  if ('IntersectionObserver' in window) {
    var spy = new IntersectionObserver(function (es) {
      es.forEach(function (en) {
        var a = nav.querySelector('a[href="#' + en.target.id + '"]'); if (!a) return;
        if (en.isIntersecting) a.setAttribute('aria-current', 'true'); else a.removeAttribute('aria-current');
      });
    }, { rootMargin: '-40% 0px -55% 0px' });
    document.querySelectorAll('section[id],footer[id]').forEach(function (s) { spy.observe(s); });
  }

  /* The path: four stages on a guilloche ribbon, like the line work on a banknote */
  var stops = [].slice.call(document.querySelectorAll('.stop')), list = document.querySelector('.stops');
  var tabs = document.createElement('div'); tabs.className = 'tabs'; tabs.setAttribute('role', 'tablist');
  tabs.setAttribute('aria-label', 'Stages of a trade finance request');
  var btns = stops.map(function (s, i) {
    var b = document.createElement('button');
    b.type = 'button'; b.className = 'tab'; b.id = 'tab-' + (i + 1); b.textContent = s.querySelector('h3').textContent.trim();
    b.setAttribute('role', 'tab'); b.setAttribute('aria-controls', s.id);
    s.setAttribute('role', 'tabpanel'); s.setAttribute('aria-labelledby', b.id);
    b.addEventListener('click', function () { pick(i); });
    tabs.appendChild(b); return b;
  });
  list.insertBefore(tabs, list.firstChild);
  tabs.addEventListener('keydown', function (e) {
    var n = { ArrowRight: cur + 1, ArrowLeft: cur - 1, Home: 0, End: btns.length - 1 }[e.key];
    if (n === undefined) return;
    e.preventDefault(); n = (n + btns.length) % btns.length; pick(n); btns[n].focus();
  });

  var box = document.querySelector('.ribbon'), svg = box.querySelector('svg'), NS = 'http://www.w3.org/2000/svg';
  var inks = ['#1D3FD1', '#C03A67', '#1B8A7A'], W, H, cur = 0, pos = 0, raf, dot, knots = [];
  function xOf(i) { return W * (2 * i + 1) / 8; }
  function el(n, a) { var e = document.createElementNS(NS, n); for (var k in a) e.setAttribute(k, a[k]); svg.appendChild(e); return e; }
  function draw() {
    W = box.clientWidth; H = box.clientHeight; if (!W) return;
    svg.setAttribute('viewBox', '0 0 ' + W + ' ' + H); svg.textContent = '';
    var step = W / 4, mid = H / 2, amp = H * .46, strands = W < 600 ? 12 : 21;
    for (var s = 0; s < strands; s++) {
      var ph = s / strands * Math.PI * 2, d = '';
      for (var x = 0; x <= W; x += 3) {
        var u = (x - step / 2) / step;                       /* whole numbers sit on a stage */
        var env = .1 + .9 * Math.pow(Math.abs(Math.sin(Math.PI * u)), 1.25);
        var y = mid + amp * env * (.72 * Math.sin(2 * Math.PI * u + ph) + .28 * Math.sin(6 * Math.PI * u - 2 * ph));
        d += (x ? 'L' : 'M') + x + ' ' + y.toFixed(1);
      }
      el('path', { d: d, stroke: inks[s % 3], 'stroke-opacity': .5 });
    }
    knots = stops.map(function (_, i) { return el('circle', { cx: xOf(i), cy: mid, r: W < 600 ? 9 : 12, fill: '#EDF1FB', stroke: '#141B4D', 'stroke-width': 1.5 }); });
    dot = el('circle', { cx: xOf(pos), cy: mid, r: W < 600 ? 5 : 7, fill: '#1D3FD1' });
  }
  function moveTo(i) {
    cancelAnimationFrame(raf);
    var from = pos, t0;
    if (still.matches) { pos = i; dot && dot.setAttribute('cx', xOf(pos)); return; }
    (function tick(t) {
      if (!t) { raf = requestAnimationFrame(tick); return; }
      t0 = t0 || t; var k = Math.min(1, (t - t0) / 650), e = k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
      pos = from + (i - from) * e; dot && dot.setAttribute('cx', xOf(pos));
      if (k < 1) raf = requestAnimationFrame(tick);
    })();
  }
  function pick(i) {
    cur = i;
    btns.forEach(function (b, n) { b.setAttribute('aria-selected', n === i); b.tabIndex = n === i ? 0 : -1; stops[n].classList.toggle('on', n === i); });
    moveTo(i);
  }
  box.addEventListener('click', function (e) { var r = box.getBoundingClientRect(); pick(Math.max(0, Math.min(3, Math.floor((e.clientX - r.left) / r.width * 4)))); });
  draw(); pick(0);
  if ('ResizeObserver' in window) new ResizeObserver(function () { if (box.clientWidth !== W) draw(); }).observe(box);

  /* Copy email */
  document.querySelectorAll('.copy').forEach(function (b) {
    var label = b.textContent;
    b.addEventListener('click', function () {
      (navigator.clipboard ? navigator.clipboard.writeText(b.dataset.copy) : Promise.reject()).then(function () { b.textContent = 'Email copied'; }, function () { b.textContent = 'Select the address to copy it'; })
        .then(function () { setTimeout(function () { b.textContent = label; }, 2500); });
    });
  });
})();
