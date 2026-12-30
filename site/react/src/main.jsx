import React, { useState } from 'react';
import { createRoot } from 'react-dom/client';
import './style.css';

const docs = '/like/';
const tiers = [
  {
    id: 'lite',
    title: 'Lite',
    packageName: 'like_lite',
    summary: 'Direct HTTP. Keep the rest of your app lean.',
    bullets: ['Dio transport and typed results', 'HTTPS by default', 'TLS setup and multipart'],
    href: 'https://github.com/AjayJasperJ/like/tree/main/packages/like_lite',
  },
  {
    id: 'basic',
    title: 'Basic',
    packageName: 'like_basic',
    summary: 'Add token injection. Keep auth decisions in your app.',
    bullets: ['Optional token supplier', 'Trusted-origin forwarding', 'Custom Dio interceptors'],
    href: 'https://github.com/AjayJasperJ/like/tree/main/packages/like_basic',
  },
  {
    id: 'full',
    title: 'Full',
    packageName: 'like',
    summary: 'The complete toolkit for apps that need more.',
    bullets: ['L1/L2 cache, SWR and ETag', 'Durable offline mutation queue', 'Queries, auth options and UI tools'],
    href: docs + 'quickstart/',
  },
];

const code = `final result = await client.get('/products/42');
if (!result.isSuccess) {
  throw StateError(result.error?.message ?? 'Request failed');
}
final product = result.data;`;

function App() {
  const [menuOpen, setMenuOpen] = useState(false);
  const [copied, setCopied] = useState(false);
  const [theme, setTheme] = useState(() => {
    try { return localStorage.getItem('like-site-theme') || 'dark'; }
    catch { return 'dark'; }
  });

  function toggleTheme() {
    const next = theme === 'dark' ? 'light' : 'dark';
    setTheme(next);
    try { localStorage.setItem('like-site-theme', next); } catch {}
  }

  async function copyCode() {
    try {
      await navigator.clipboard.writeText(code);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1600);
    } catch {
      setCopied(false);
    }
  }

  return (
    <main data-theme={theme}>
      <header className="topbar">
        <a className="brand" href="/like/" aria-label="LIKE home">
          <span className="brand-mark">L<span>.</span></span>
          <span>LIKE <small>for Flutter</small></span>
        </a>
        <nav className={menuOpen ? 'nav nav-open' : 'nav'} aria-label="Main navigation">
          <a href={docs + 'quickstart/'} onClick={() => setMenuOpen(false)}>Guides</a>
          <a href={docs + 'examples/'} onClick={() => setMenuOpen(false)}>Examples</a>
          <a href="https://github.com/AjayJasperJ/like" onClick={() => setMenuOpen(false)}>GitHub</a>
        </nav>
        <div className="top-actions">
          <span className="release-chip"><i /> 3.0.0-beta.3</span>
          <button className="theme-button" onClick={toggleTheme} aria-label="Switch color theme">
            {theme === 'dark' ? '☼' : '◐'}
          </button>
          <button className="menu-button" onClick={() => setMenuOpen(!menuOpen)} aria-expanded={menuOpen} aria-label="Toggle menu">
            {menuOpen ? 'Close' : 'Menu'}
          </button>
        </div>
      </header>

      <section className="hero">
        <div className="hero-copy">
          <div className="eyebrow"><span /> A networking toolkit built on Dio</div>
          <h1>Networking shaped<br />around <em>your app.</em></h1>
          <p className="hero-lede">Start with direct HTTP. Add token injection when you need it. Bring in caching and offline recovery when your product calls for them.</p>
          <div className="hero-actions">
            <a className="button button-primary" href={docs + 'quickstart/'}>Read the quick start <span>↗</span></a>
            <a className="button button-quiet" href="https://github.com/AjayJasperJ/like">Explore the source <span>↗</span></a>
          </div>
          <p className="beta-note"><b>Beta 3 preview</b> · 3.0 is still under evaluation; stable release comes after its checks are complete.</p>
        </div>
        <div className="code-card" aria-label="Dart request example">
          <div className="code-title"><span><i /> <i /> <i /></span><small>products_service.dart</small><button onClick={copyCode}>{copied ? 'Copied' : 'Copy'}</button></div>
          <pre><code><span className="code-muted">// A typed result at your service boundary</span>{'\n'}<span className="code-purple">final</span> result = <span className="code-purple">await</span> client.get(<span className="code-green">'/products/42'</span>);{'\n'}<span className="code-purple">if</span> (!result.isSuccess) {'{'}{'\n'}  <span className="code-purple">throw</span> StateError(result.error?.message ??{'\n'}    <span className="code-green">'Request failed'</span>);{'\n'}{'}'}{'\n'}<span className="code-purple">final</span> product = result.data;</code></pre>
          <div className="code-footer"><span className="pulse" /> typed results <b>·</b> cancelable <b>·</b> injectable</div>
        </div>
        <div className="hero-gridline" />
      </section>

      <section className="section tiers-section" id="profiles">
        <div className="section-heading">
          <div><div className="eyebrow">Three ways to start</div><h2>Pick the surface you need.</h2></div>
          <a className="text-link" href={docs + 'architecture/'}>Compare the profiles <span>↗</span></a>
        </div>
        <div className="tiers">
          {tiers.map((tier, index) => (
            <article className={'tier tier-' + tier.id} key={tier.id}>
              <div className="tier-top"><span className="tier-index">0{index + 1}</span><span className="tier-label">{tier.title}</span></div>
              <h3><code>{tier.packageName}</code></h3>
              <p>{tier.summary}</p>
              <ul>{tier.bullets.map(item => <li key={item}><span>↗</span>{item}</li>)}</ul>
              <a href={tier.href}>View {tier.title} details <span>↗</span></a>
            </article>
          ))}
        </div>
        <p className="small-note"><code>like_core</code> contains shared types. The three app-facing profiles are available in this repository; confirm pub.dev publication before adding a package.</p>
      </section>

      <section className="section capabilities">
        <div className="eyebrow">Full profile</div>
        <h2>Keep the pieces that earn their place.</h2>
        <p className="section-intro">Use the complete client when your application needs coordinated behavior across requests, cache, sessions and state.</p>
        <div className="cap-grid">
          <div><span className="cap-num">01</span><h3>Cache with clear policy</h3><p>Memory and persistent cache, stale-while-revalidate, ETag validation and tag invalidation.</p></div>
          <div><span className="cap-num">02</span><h3>Queue opted-in writes</h3><p>Persist eligible mutations for later replay with session ownership and idempotency support.</p></div>
          <div><span className="cap-num">03</span><h3>Own your auth boundary</h3><p>Choose managed behavior or keep token refresh and logout in your application.</p></div>
          <div><span className="cap-num">04</span><h3>Keep state elsewhere</h3><p>Inject the HTTP client into Provider, Riverpod, BLoC/Cubit or your own architecture.</p></div>
        </div>
      </section>

      <section className="section bottom-cta">
        <div className="cta-orb" />
        <div className="eyebrow">Ready to build?</div>
        <h2>Keep your architecture.<br /><em>Make requests simpler.</em></h2>
        <p>Start with the guide, then move through the examples at your own pace.</p>
        <div className="hero-actions">
          <a className="button button-primary" href={docs + 'quickstart/'}>Start with the guide <span>↗</span></a>
          <a className="button button-quiet" href="https://github.com/AjayJasperJ/like/blob/main/CHANGELOG.md">Read the beta notes <span>↗</span></a>
        </div>
      </section>

      <footer className="footer">
        <a className="brand" href="/like/"><span className="brand-mark">L<span>.</span></span><span>LIKE <small>Link Intelligent Kernel Engine</small></span></a>
        <span>Flutter networking, with room for your architecture.</span>
        <a href="https://github.com/AjayJasperJ/like">GitHub ↗</a>
      </footer>
    </main>
  );
}

createRoot(document.getElementById('root')).render(<App />);
