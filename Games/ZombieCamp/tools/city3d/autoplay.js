// Máy tự chơi 36 khu để tìm chỗ kẹt. Mở index.html#still rồi dán vào console, hoặc chạy qua Playwright.
(() => { const out = [], D = demo; let bad = 0; const times = [];
  for (let s = 1; s <= 36; s++) { D.load((s - 1) % 3, s); D.setAuto(true); let t = 0, lx = D.hero.x, lz = D.hero.z, still = 0, worst = 0, inwall = 0;
    while (t < 600 && D.got < 6) { D.live(1 / 30, t); t += 1 / 30; if (Math.hypot(D.hero.x - lx, D.hero.z - lz) > .5) { lx = D.hero.x; lz = D.hero.z; still = 0; } else still += 1 / 30; worst = Math.max(worst, still); if (!D.nav.free(D.hero.x, D.hero.z)) inwall++; }
    times.push(t | 0); if (D.got < 6 || worst > 12 || inwall > 5) { bad++; out.push([s, D.got, t | 0, worst, inwall]); } }
  return JSON.stringify({ bad, out, times }); })()
