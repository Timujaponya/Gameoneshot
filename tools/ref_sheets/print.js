// Sayfaları PDF'e basar: <klasör>/html/<ad>.html -> <klasör>/pack/<ad>/<ad>-reference-sheet.pdf
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

(async () => {
	const out = path.resolve(process.argv[2] || 'out/ref');
	const browser = await chromium.launch();
	const page = await browser.newPage();
	for (const file of fs.readdirSync(path.join(out, 'html')).filter((name) => name.endsWith('.html'))) {
		const id = path.basename(file, '.html');
		await page.goto('file://' + path.join(out, 'html', file));
		await page.evaluate(() => document.fonts.ready);
		// Sayfadan taşan metin kesilir; sessizce geçmesin.
		const spill = await page.$$eval('section', (all) => all.map((one, i) => [i + 1, one.scrollHeight - one.clientHeight]).filter((one) => one[1] > 1));
		if (spill.length) {
			console.error(`TAŞMA ${id}: ${JSON.stringify(spill)}`);
			process.exitCode = 1;
		}
		await page.pdf({ path: path.join(out, 'pack', id, `${id}-reference-sheet.pdf`), preferCSSPageSize: true, printBackground: true });
	}
	await browser.close();
})();
