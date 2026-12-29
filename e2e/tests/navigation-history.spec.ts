import { expect, test, type Page } from '@playwright/test';

test('deep links, push, and replace preserve application state', async ({ page }) => {
  await page.goto('/deep?mode=e2e');

  await expect(page.locator('#location')).toHaveText('/deep?mode=e2e');
  await page.getByRole('button', { name: 'Increment preserved state' }).click();
  await expect(page.locator('#preserved-count')).toHaveText('count: 1');

  await page.getByRole('button', { name: 'Push first URL' }).click();
  await expect(page).toHaveURL(/\/first\?from=push$/);
  await expect(page.locator('#location')).toHaveText('/first?from=push');
  await expect(page.locator('#preserved-count')).toHaveText('count: 1');

  await page.getByRole('button', { name: 'Replace with second URL' }).click();
  await expect(page).toHaveURL(/\/second\?from=replace$/);
  await expect(page.locator('#location')).toHaveText('/second?from=replace');
  await expect(page.locator('#preserved-count')).toHaveText('count: 1');
});

test('back and forward traverse same-origin history without reloads', async ({ page }) => {
  await page.goto('/origin');
  await page.getByRole('button', { name: 'Increment preserved state' }).click();
  await page.getByRole('button', { name: 'Push first URL' }).click();
  await page.getByRole('button', { name: 'Replace with second URL' }).click();

  await page.getByRole('button', { name: 'Go back' }).click();
  await expect(page).toHaveURL(/\/origin$/);
  await expect(page.locator('#location')).toHaveText('/origin');
  await expect(page.locator('#preserved-count')).toHaveText('count: 1');

  await page.getByRole('button', { name: 'Go forward' }).click();
  await expect(page).toHaveURL(/\/second\?from=replace$/);
  await expect(page.locator('#location')).toHaveText('/second?from=replace');
  await expect(page.locator('#preserved-count')).toHaveText('count: 1');
});

/** Fails on uncaught page errors and records whether the page reloaded. */
async function openLinks(page: Page, { routing }: { routing: boolean }) {
  const errors: string[] = [];
  page.on('pageerror', error => errors.push(String(error)));
  await page.goto('/origin');
  await expect(page.locator('#routing')).toHaveText('routing: false');
  if (routing) {
    await page.getByRole('button', { name: 'Toggle link routing' }).click();
    await expect(page.locator('#routing')).toHaveText('routing: true');
  }
  await page.evaluate(() => { document.documentElement.dataset.sentinel = 'present'; });
  return {
    errors,
    reloaded: () => page.evaluate(() => document.documentElement.dataset.sentinel !== 'present'),
  };
}

test('links navigate natively without an on_url_request subscription', async ({ page }) => {
  const { errors, reloaded } = await openLinks(page, { routing: false });
  await page.getByRole('link', { name: 'Plain link' }).click();
  await expect(page).toHaveURL(/\/linked$/);
  await expect(page.locator('#location')).toHaveText('/linked');
  expect(await reloaded()).toBe(true);
  expect(errors).toEqual([]);
});

test('links return to native navigation after on_url_request is removed', async ({ page }) => {
  const { reloaded } = await openLinks(page, { routing: true });
  await page.getByRole('link', { name: 'Plain link' }).click();
  await expect(page.locator('#location')).toHaveText('/linked');
  expect(await reloaded()).toBe(false);

  await page.getByRole('button', { name: 'Toggle link routing' }).click();
  await expect(page.locator('#routing')).toHaveText('routing: false');
  await page.getByRole('link', { name: 'Nested URL link' }).click();
  await expect(page.locator('#location')).toHaveText('/login?next=https://example.com/a?b=1#top');
  expect(await reloaded()).toBe(true);
});

test('links whose query contains a URL are routed in the app', async ({ page }) => {
  const { errors, reloaded } = await openLinks(page, { routing: true });
  await page.getByRole('link', { name: 'Nested URL link' }).click();
  await expect(page.locator('#request')).toHaveText('internal /login?next=https://example.com/a?b=1#top');
  await expect(page.locator('#location')).toHaveText('/login?next=https://example.com/a?b=1#top');
  await expect(page).toHaveURL(/\/login\?next=https:\/\/example\.com\/a\?b=1#top$/);
  expect(await reloaded()).toBe(false);
  expect(errors).toEqual([]);
});

test('cross-origin and non-HTTP links are reported as external requests', async ({ page }) => {
  const { errors } = await openLinks(page, { routing: true });
  await page.getByRole('link', { name: 'External link' }).click();
  await expect(page.locator('#request')).toHaveText('external https://example.com/elsewhere');
  await page.getByRole('link', { name: 'Mail link' }).click();
  await expect(page.locator('#request')).toHaveText('external mailto:team:rabbita@example.com');
  expect(errors).toEqual([]);
});

for (const routing of [false, true]) {
  test(`target=_blank opens a new tab with routing ${routing ? 'on' : 'off'}`, async ({ page }) => {
    await openLinks(page, { routing });
    const popup = page.waitForEvent('popup');
    await page.getByRole('link', { name: 'New tab link' }).click();
    await expect(await popup).toHaveURL(/\/blank$/);
    await expect(page).toHaveURL(/\/origin$/);
    await expect(page.locator('#request')).toHaveText('');
  });
}

test('download links are left to the browser', async ({ page }) => {
  await openLinks(page, { routing: true });
  const download = page.waitForEvent('download');
  await page.getByRole('link', { name: 'Download link' }).click();
  expect((await download).suggestedFilename()).toBe('report.html');
  await expect(page.locator('#request')).toHaveText('');
});

for (const modifier of ['Shift', 'Control', 'Alt', 'Meta'] as const) {
  test(`${modifier}-click is left to the browser`, async ({ page }) => {
    await openLinks(page, { routing: true });
    // What the browser does with each modifier varies by platform, so observe
    // whether Rabbita captured the click and then stop the default action.
    await page.evaluate(() => {
      document.addEventListener('click', event => {
        document.documentElement.dataset.captured = String(event.defaultPrevented);
        event.preventDefault();
      });
    });
    await page.getByRole('link', { name: 'Plain link' }).dispatchEvent('click', {
      button: 0,
      shiftKey: modifier === 'Shift',
      ctrlKey: modifier === 'Control',
      altKey: modifier === 'Alt',
      metaKey: modifier === 'Meta',
    });
    await expect(page.locator('html')).toHaveAttribute('data-captured', 'false');
    await expect(page.locator('#request')).toHaveText('');
  });
}

for (const routing of [false, true]) {
  test(`a click cancelled by the app is not followed with routing ${routing ? 'on' : 'off'}`, async ({ page }) => {
    await openLinks(page, { routing });
    const link = page.getByRole('link', { name: 'Cancellable link' });
    // The cancelling handler is added after the link has been mounted.
    await page.getByRole('button', { name: 'Toggle disabled link' }).click();
    await expect(link).toHaveAttribute('aria-disabled', 'true');
    // `force` clicks despite aria-disabled, which a real mouse can also do.
    await link.click({ force: true });
    await page.getByRole('button', { name: 'Increment preserved state' }).click();
    await expect(page.locator('#preserved-count')).toHaveText('count: 1');
    await expect(page.locator('#request')).toHaveText('');
    await expect(page).toHaveURL(/\/origin$/);

    await page.getByRole('button', { name: 'Toggle disabled link' }).click();
    await expect(link).not.toHaveAttribute('aria-disabled', 'true');
    await link.click();
    await expect(page).toHaveURL(/\/cancelled$/);
  });
}
