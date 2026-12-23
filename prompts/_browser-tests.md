
# Browser tests

After you finish, the loop opens this app in a real headless Chrome ({{BROWSER_PAGE}}), at desktop and phone size, and fails the round on errors in the console, files that don't load or a blank page. Then it runs the app's own tests in worktree/browser-tests/*.test.mjs. The results are in the checks file. You can't run them yourself.

If your change affects what the user sees or clicks, add or update a test there. Test what the user does and sees, not internals:

    export default ({ test }) => {
      test('saving shows a message', async ({ page, assert, root }) => {
        await page.open();                       // the app's page; open('other.html') is relative to it
        await page.fill('#name', 'Ada');
        await page.click('text=Save');           // CSS selector, or text= for the exact visible text
        await page.expectText('#status', 'Saved');
        assert.equal(await page.count('.row'), 1);
      });
    };

- Every test starts with a clean browser profile. `root` is the app's folder.
- `page` also has: `reload()`, `hover(sel)`, `press('Shift+Tab')`, `select(sel, valueOrLabel)`, `setFiles(sel, paths)`, `text(sel)`, `box(sel)` (x, y, width, height), `resize(width, height)`, `eval(fn, ...args)` and `waitFor(fn, ...args)` (both run fn in the page), `screenshot(name)`, `requests` (URLs loaded so far), `allowErrors(textOrRegExp)`.
- Actions and `expectText` wait up to 5 seconds by themselves. Don't use fixed delays. A test may take 30 seconds.
- A test also fails on console errors and failed loads. If one is expected, use `allowErrors` in that test. browser-tests/ignore.txt (one piece of text per line, `#` for comments) does it for every test and the basic checks: use it only for errors the user would never notice, and say so in the change note.
- Only invented data. No packages: these files may import only Node's own modules and the app's files.
