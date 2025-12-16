import { test } from '@playwright/test';

/**
 * Example test file demonstrating Playwright capabilities
 *
 * This file shows various common testing patterns you can use
 * in your E2E tests. Feel free to modify or delete this file.
 */

test.describe('Example Tests', () => {
  test('basic navigation test', async ({ page }) => {
    await page.goto('/');

    // Check page title
    const title = await page.title();
    console.log('Page title:', title);
  });
});
