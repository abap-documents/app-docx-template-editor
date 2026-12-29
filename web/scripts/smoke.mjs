import {chromium} from "playwright";
import {serve} from "@abap-documents/tools/tools/app/serve.mjs";
import assert from "node:assert/strict";
import fs from "node:fs/promises";

const server = process.env.DEMO_URL ? null : await serve(0);
const url = process.env.DEMO_URL || "http://127.0.0.1:" + server.address().port + "/app-docx-template-editor/";
let browser, page;
try {
  browser = await chromium.launch();
  page = await browser.newPage({viewport: {width: 1600, height: 1000}});
  const failures = [];
  page.on("pageerror", error => failures.push(error.message));
  page.on("console", msg => {
    if (msg.type() === "error") console.error(msg.text().slice(0, 400));
  });
  page.on("request", req => {
    if (req.method() === "POST") failures.push("Unexpected network POST " + req.url());
  });
  const click = name => page.getByRole("button", {name, exact: true}).first().click();
  const visible = text => page.getByText(text, {exact: false}).first().waitFor({timeout: 90000});
  await page.goto(url, {waitUntil: "domcontentloaded"});
  await visible("3 fields filled");
  // Every field has the name its label shows.
  for (const name of ["Detected placeholders", "Filled preview", "Original template", "Order items", "Order number", "Customer name",
    "Company for business templates", "Street for business templates", "Note (printed only when it is filled)"])
    assert.equal(await page.getByRole("textbox", {name, exact: true}).count(), 1, name);

  const [file] = await Promise.all([page.waitForEvent("download"), click("Filled DOCX")]);
  assert.equal(file.suggestedFilename(), "filled.docx");
  const content = await fs.readFile(await file.path());
  assert.ok(content.includes("PK"), "Unexpected export content");
  // A logo for a template without delivery data is refused; the template stays usable with its values.
  await page.locator("input[type=file]").nth(1).setInputFiles({name: "logo.png", mimeType: "image/png", buffer: Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64")});
  await visible("unresolved placeholders");
  await click("Preview");
  await page.getByText("3 fields filled", {exact: false}).first().waitFor({timeout: 15000});
  assert.ok((await page.locator("input").evaluateAll(all => all.map(e => e.value))).includes("Alex Miller"));

  // A file that is no Word document is refused; the current template and its values stay.
  await page.locator("input[type=file]").nth(0).setInputFiles({name: "broken.docx", mimeType: "application/octet-stream", buffer: Buffer.from("no Word file")});
  await page.getByText("3 fields filled", {exact: false}).first().waitFor({state: "hidden", timeout: 15000});
  await click("Preview");
  await page.getByText("3 fields filled", {exact: false}).first().waitFor({timeout: 15000});
  assert.ok((await page.locator("input").evaluateAll(all => all.map(e => e.value))).includes("Alex Miller"));

  await click("Delivery example");
  await visible("sample items");
  await page.evaluate(app => sessionStorage.setItem("adoc.transfer." + app, JSON.stringify({
    project: {name: "Smoke"}, title: "Smoke", buyer: "Example", number: "42", rows: "Pump;2;", source: "Hello", until: Date.now()+60000
  })), "z2ui5_cl_docx_editor");
  await page.goto(url, {waitUntil: "domcontentloaded"});
  await page.getByText("Return snapshot to Studio", {exact:true}).waitFor({timeout:90000});
  await page.getByText('Tools · Alt+M',{exact:true}).waitFor();
  await page.keyboard.press('Alt+m');
  await page.locator('details[open] nav a[href="/app-branding-editor/"]').waitFor();
  await page.keyboard.press('Alt+m');
  // On a Mac the Option key turns M into the character µ: the menu opens all the same.
  const option = key => page.evaluate(key => document.dispatchEvent(
    new KeyboardEvent("keydown", {altKey: true, key, bubbles: true, cancelable: true})), key);
  assert.equal(await page.locator("details[open] nav").count(), 0);
  await option("µ");
  await page.locator('details[open] nav a[href="/app-branding-editor/"]').waitFor({timeout: 5000});
  await option("µ");
  assert.equal(await page.locator("details[open] nav").count(), 0);
  assert.deepEqual(failures, []);
  console.log(url, file.suggestedFilename(), content.length, "bytes");
} catch (error) {
  console.error(await page?.locator("body").innerText({timeout: 3000}).catch(() => ""));
  throw error;
} finally {
  await browser?.close();
  server?.close();
}
