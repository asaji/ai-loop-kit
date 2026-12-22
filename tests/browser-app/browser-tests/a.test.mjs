export default ({ test }) => {
  test('form', async ({ page, assert, root }) => {
    await page.open(); await page.fill('#n', 'Zoë'); await page.fill('#d', '2026-01-02'); await page.select('#s', 'Bean');
    await page.click('text=Greet'); await page.expectText('#o', 'Hi Zoë b 2026-01-02');
    await page.fill('#n', ''); assert.equal(await page.eval(() => document.querySelector('#n').value), '');
    await page.hover('#h'); await page.expectText('#o', /^hovered$/);
    await page.press('Shift+Tab'); await page.expectText('#k', 'S+Tab');
    await page.setFiles('#f', root + '/index.html'); await page.expectText('#o', 'index.html');
    await page.reload(); assert.equal(await page.eval(() => localStorage.x), '1'); assert.equal(await page.count('p'), 2);
  });
  test('clean profile', async ({ page, assert }) => { await page.open(); assert.equal(await page.eval(() => localStorage.x ?? null), null); });
};
