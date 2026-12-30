'use client'
// Used by check/react.mjs, in a Vite and a Next.js app. The short way to do it is in AGENT.md.
import { useEffect, useRef, useState } from 'react'

export function Meter() {
  const box = useRef(null)
  useEffect(() => {
    const el = box.current
    let end
    const start = () => { end = window.phyzome.on('frame', () => { el.style.scale = 1 + window.phyzome.level('bass') * .3 }) }
    window.phyzome ? start() : window.addEventListener('phyzome', start, { once: true })
    return () => { window.removeEventListener('phyzome', start); end?.() }
  }, [])
  return <i ref={box} id="meter" style={{ display: 'block', width: 40, height: 40, background: '#e2401b' }} />
}

export function Play({ icon }) {
  return <button id="play" data-dance="play" data-playing="Stop">{icon && <svg id="icon" width="14" height="14"><circle r="7" cx="7" cy="7" /></svg>}Play {icon ? 'it' : 'song'}</button>
}

export default function Home() {
  const [n, setN] = useState(0), [list, setList] = useState(['Brakes', 'Gears', 'Lights']), [dark, setDark] = useState(false), [pink, setPink] = useState(false), [icon, setIcon] = useState(true), [all, setAll] = useState(true)
  return <main>
    <section className="show" data-dance="show #e2401b #1b2440">
      <h1 id="head">{n ? `We fixed ${n} today.` : 'We fix it while you wait.'}</h1>
      <p id="para" style={{ color: pink ? '#aa0066' : undefined }}>Bikes and <b>{n}</b> wheelchairs.</p>
      <Play icon={icon} />
    </section>
    <nav>
      <button id="count" onClick={() => setN(n + 1)}>count</button><button id="add" onClick={() => setList([...list, 'New ' + list.length])}>add</button>
      <button id="turn" onClick={() => setList([...list].reverse())}>turn round</button><button id="less" onClick={() => setList(list.slice(1))}>less</button>
      <button id="dark" onClick={() => setDark(!dark)}>class</button><button id="pink" onClick={() => setPink(!pink)}>style</button>
      <button id="icon-off" onClick={() => setIcon(!icon)}>icon</button><button id="hide" onClick={() => setAll(!all)}>hide</button><button id="other" data-dance="play" data-song="/corner-dust.json">other song</button>
    </nav>
    {all && <section id="low" className={dark ? 'dark' : ''} data-dance="ground #1b2440 #ffc93c" data-dance-corner-dust="ground #0f5c4a"><h2 data-dance="apart" data-dance-corner-dust="none">Ready today</h2>
      <ul>{list.map(x => <li key={x} data-dance="jump" data-dance-corner-dust="sway">{x}</li>)}</ul>
      <div id="flower" data-dance="flower" style={{ width: 160 }} /><hr data-dance="string" /><Meter /></section>}
  </main>
}
