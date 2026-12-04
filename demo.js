// Demo data for testing. Loaded only when the page is opened with ?demo (add) or ?demo=clear (remove).
// Every demo entry's id starts with "mock-", so clearing never touches your own entries.
window.journalDemo = {
  async clear() {
    let n = 0;
    for (const e of await dbAll()) if (e.id.startsWith('mock-')) { await dbDel(e.id); n++; }
    return n;
  },

  async add({ year = 2026, months = [10, 8], daysPerMonth = 15 } = {}) { // months are 0-based: 10 = Nov, 8 = Sep
    const pick = a => a[Math.floor(Math.random() * a.length)];
    const p2 = n => String(n).padStart(2, '0');
    const randDays = (y, m, n) => {
      const dim = new Date(y, m + 1, 0).getDate(), s = new Set();
      while (s.size < Math.min(n, dim)) s.add(1 + Math.floor(Math.random() * dim));
      return [...s].map(d => `${y}-${p2(m + 1)}-${p2(d)}`);
    };
    const T = [
      ['Morning run', '😊', 'Did 5k along the river before work. Legs felt heavy at first but the last kilometre was great.', 'Riverside', '#f6a96b'],
      ['Coffee with Priya', '😊', 'Caught up after months. She is moving to Lisbon in spring — we made plans to visit.', 'Café', '#b08968'],
      ['Long day at work', '😴', 'Back-to-back meetings. Shipped the release though, so that is a win.', null],
      ['Farmers market', '🤩', 'Bought way too many apples and a jar of local honey. The pumpkin stall was unreal.', 'Market', '#e9a03b'],
      ['Rainy Sunday', '😐', 'Stayed in, read two chapters, made soup. Quiet and slow.', null],
      ['Hike up the ridge', '🤩', 'Clear skies at the top. Could see all the way to the coast.', 'Ridge', '#5f9e7a'],
      ['Dinner with family', '😊', 'Mum made her lasagna. Dad told the same stories and we laughed anyway.', 'Dinner', '#c2603a'],
      ['Feeling low', '😔', 'Not sure why today was heavy. Went for a short walk and wrote this. Tomorrow is new.', null],
      ['Movie night', '😊', 'Rewatched an old favourite. Still holds up.', null],
      ['Beach sunset', '🤩', 'Walked barefoot until the sun disappeared. The sky went pink then purple.', 'Sunset', '#e0628a'],
      ['Learning guitar', '😐', 'Practised chord changes for 30 minutes. Fingertips are sore. G to C is getting smoother.', null],
      ['Frustrating commute', '😡', 'Train cancelled, bus packed. Got in 40 minutes late.', null],
      ['Baking day', '😊', 'First attempt at sourdough. Dense, but edible! Next time: longer proof.', 'Sourdough', '#d4a373'],
      ['Garden update', '😊', 'Tomatoes finally ripening. Planted garlic for next year.', 'Garden', '#6a994e'],
      ['Late night thoughts', '😴', 'Thinking about what I want next year to look like. More travel, less scrolling.', null],
      ['Museum visit', '🤩', 'Spent three hours in the modern art wing. The light installation was the highlight.', 'Gallery', '#6c63ff'],
      ['Quiet evening', '😐', 'Tea, a candle, and a podcast. Exactly what I needed.', null],
      ['Bike ride', '😊', 'Explored the new trail by the lake. Spotted a heron.', 'Lake', '#4a90a4'],
      ['Autumn leaves', '🤩', 'The park is all orange and red now. Took a hundred photos.', 'Autumn', '#d9622b'],
      ['Phone call with Grandma', '😢', 'She sounded tired. Promised to visit next weekend.', null],
    ];
    async function photo(label, col) { // placeholder "photo": gradient + label
      const c = document.createElement('canvas'); c.width = 960; c.height = 640;
      const g = c.getContext('2d');
      const gr = g.createLinearGradient(0, 0, 960, 640); gr.addColorStop(0, col); gr.addColorStop(1, '#1f2a44');
      g.fillStyle = gr; g.fillRect(0, 0, 960, 640);
      g.fillStyle = 'rgba(255,255,255,.15)';
      for (let i = 0; i < 6; i++) { g.beginPath(); g.arc(Math.random() * 960, Math.random() * 640, 40 + Math.random() * 140, 0, 7); g.fill(); }
      g.fillStyle = '#fff'; g.font = 'bold 72px sans-serif'; g.fillText(label, 60, 580);
      const b = await new Promise(r => c.toBlob(r, 'image/jpeg', 0.85));
      return { id: uid(), name: label.toLowerCase() + '.jpg', type: 'image/jpeg', size: b.size, blob: b };
    }

    let n = 0;
    for (const date of months.flatMap(m => randDays(year, m, daysPerMonth))) {
      const hours = Math.random() < 0.35
        ? [7 + Math.floor(Math.random() * 5), 17 + Math.floor(Math.random() * 5)]
        : [8 + Math.floor(Math.random() * 13)];
      for (const h of hours) {
        const [title, mood, body, label, col] = pick(T);
        const atts = label && Math.random() < 0.8 ? [await photo(label, col)] : [];
        await dbPut({
          id: 'mock-' + uid(), date, time: `${p2(h)}:${p2(Math.floor(Math.random() * 60))}`,
          title, body, html: `<p>${esc(body)}</p>` + atts.map(a => `<img data-att="${a.id}">`).join(''),
          mood, attachments: atts, created: Date.now(), updated: Date.now(),
        });
        n++;
      }
    }
    return n;
  },
};
