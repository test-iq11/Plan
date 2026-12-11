const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');

const filename = path.resolve(process.argv[2]);
const root = path.dirname(filename);
const snapshots = process.env.PREVIEW_SCREENSHOTS || root;

(async () => {
  const browser = await chromium.launch();
  try {
    const context = await browser.newContext({ viewport: { width:390, height:844 }, locale:'ar-IQ', offline:true });
    const page = await context.newPage();
    const faults = [];
    page.on('pageerror', problem => faults.push(problem.message));
    await page.goto(pathToFileURL(filename).href);
    await page.evaluate(() => document.fonts.ready);
    await page.locator('#val-lesson').waitFor();
    const curriculum = await page.evaluate(() =>
      JSON.parse(document.querySelector('#catalog').textContent).reduce(
        (a,l)=>({...a,[l.grade]:(a[l.grade]||0)+1}),{}));
    assert.equal(Object.values(curriculum).reduce((a,b)=>a+b,0),503);
    assert.equal(await page.locator('html').getAttribute('dir'),'rtl');
    assert.equal(await page.locator('.tool-panel .action-grid button').count(),4);
    assert.equal(await page.locator('#val-lesson').textContent(),'جمع الأعداد الصحيحة');
    async function datesMatch(){
      const a=await page.locator('.date-grid .date').first().boundingBox();
      const b=await page.locator('.date-grid .date').last().boundingBox();
      assert.ok(Math.abs(a.width-b.width)<1);
      assert.ok(Math.abs(a.height-b.height)<1);
      assert.ok(a.x>b.x);
    }
    async function noOverflow(){
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth));
    }
    await datesMatch();
    await noOverflow();
    await page.screenshot({path:path.join(snapshots,'daily.png')});
    await page.locator('[data-picker="grade"]').click();
    assert.equal(await page.locator('#dialog-title').textContent(),'اختر الصف');
    assert.equal(await page.locator('#choices [data-option]').count(),6);
    await page.locator('#choices [data-option="4"]').click();
    assert.match(await page.locator('#val-grade').textContent(),/الرابع/);
    await page.locator('[data-picker="chapter"]').click();
    assert.ok(await page.locator('#choices [data-option]').count()>1);
    await page.locator('#choices [data-option]').nth(1).click();
    await page.locator('[data-picker="lesson"]').click();
    const topic=await page.locator('#choices [data-option]').first().textContent();
    await page.locator('#search-lesson').fill(topic.trim());
    await page.screenshot({path:path.join(snapshots,'selector.png')});
    await page.locator('#choices [data-option]').first().click();
    await page.locator('[data-date="first"]').fill('2026-12-15');
    assert.match(await page.locator('.date-value').first().textContent(),/١٥ كانون الأول/);
    await page.locator('[data-action="margins"]').click();
    await page.locator('[data-preset="5"]').click();
    await page.locator('[data-action="apply-margins"]').click();
    assert.match(await page.locator('#viewer .paper').getAttribute('style'),/--print-padding:5mm 5mm 5mm 5mm/);
    await page.evaluate(() => { window.print = () => { window.printInvoked = true; }; });
    await page.locator('[data-action="export"]').click();
    assert.match(await page.locator('.export-detail').innerText(),/الرابع/);
    await page.screenshot({path:path.join(snapshots,'export.png')});
    await page.locator('[data-action="export-confirm"]').click();
    assert.equal(await page.locator('#print-stage .paper').count(),curriculum[4]);
    assert.equal(await page.evaluate(()=>window.printInvoked),true);
    await page.locator('[data-mode="annual"]').click();
    await datesMatch();
    await noOverflow();
    assert.equal(await page.locator('[data-mode="annual"]').getAttribute('aria-pressed'),'true');
    await page.screenshot({path:path.join(snapshots,'annual.png')});
    await page.locator('[data-picker="annual-style"]').click();
    assert.equal(await page.locator('.gallery .choice').count(),16);
    await page.locator('.gallery [data-option="sapphire"]').click();
    assert.match(await page.locator('#viewer .paper').getAttribute('style'),/#234681/);
    await page.locator('[data-action="preview"]').click();
    assert.ok(await page.locator('#dialog .annual-table tbody tr').count()>0);
    await page.locator('[data-action="close"]').click();
    await page.locator('[data-action="print"]').click();
    assert.equal(await page.locator('#print-stage .paper').count(),1);
    assert.ok(await page.locator('#print-stage .annual-table tbody tr').count()>20);
    await page.setViewportSize({width:320,height:740});
    await datesMatch();
    await noOverflow();
    await page.setViewportSize({width:1280,height:900});
    await page.locator('[data-mode="daily"]').click();
    await datesMatch();
    await noOverflow();
    await page.screenshot({path:path.join(snapshots,'desktop.png')});
    assert.deepEqual(faults,[]);
    console.log('Verified offline Arabic preview, selectors, date geometry, controls, margins, design gallery, both sections and full-grade export.');
  } finally {
    await browser.close();
  }
})().catch(error=>{console.error(error);process.exitCode=1;});
