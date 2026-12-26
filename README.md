# Word Template Editor

[Open the browser demo](https://abap-documents.github.io/app-docx-template-editor/) · No SAP login required. Reload to reset the example.

Download the sample template or open a Word DOCX with text markers such
as {CUSTOMER}. Edit the detected fields, review the extracted text and save
the filled Word document. Repeated markers share one value. Empty fields
block the filled export. The preview shows extracted text, not pagination.
Use simple ABAP component names, up to 30 characters. Nested paths, loops,
conditions, pictures and typed formatters are inspection only in generic mode.
Download ABAP to get a type for the detected fields.

Choose Delivery example to fill repeating T_ITEMS and a conditional NOTE.
Paste a resolved Studio text into the note or clear it to hide the paragraph.
For your own delivery template, use the exported type. To replace a logo,
give a picture the alternative text {LOGO} in Word, upload the template and
select Delivery logo. The built-in example contains no picture.
Delivery data includes sample items. Always check output before use.

![Example screen](docs/example.png)

## Run in SAP

Install the following dependencies with abapGit, then this repository in its
own package. The links point to the revisions used for verification.

- [abap2UI5](https://github.com/abap2UI5/abap2UI5/tree/24a7703b76542c03cdf1b88826843f39f2b34adf)
- [ui-toolkit](https://github.com/abap2UI5-addons/ui-toolkit/tree/c5ce28796af47fb71d4bfbec6ece95b40ee49ef9)
- [abap-docx](https://github.com/abap-documents/abap-docx/tree/9fb00611c905b375657fa29e17ec20f6143bb24e)

Open `?app_start=z2ui5_cl_docx_editor` on your abap2UI5 endpoint.
Choose **Example** to replace the current work with the sample. Edits live
in the current app session. Download your work before leaving. Uploaded files
are processed on your ABAP system. Use trusted inputs only.

## Development

Run `npm ci` and `npm test` with Node.js 22 and Git. The scripts fetch
the revisions in [.github/upstream.json](.github/upstream.json) under
`.deps`, check Standard ABAP 7.50 syntax and UI5 controls, and run the
app's ABAP Unit tests on the transpiled framework. Run `npm run test:unit`
to repeat just the ABAP tests.

`abaplint.jsonc` enables every abaplint rule except the ones it sets to `false`.
The file has no comments because the compatibility check reads it as plain JSON:

- `object_naming`, `class_attribute_names`, `local_variable_names`,
  `method_parameter_names`, `no_prefixes`: the names follow the abap2UI5 style.
- `no_public_attributes`: abap2UI5 binds public attributes.
- `no_dynamic_stuff`: the fields come from the opened template.
- `keep_single_parameter_on_one_line`: contradicts the layout of the view chain.
- `no_inline_in_optional_branches`: contradicts `prefer_inline`.
- `prefer_raise_exception_new`: needs ABAP 7.52, the source is for 7.50.
- `check_subrc`, `sy_modification`: the generated 7.02 code does not follow them.

## Browser demo

The [PDF editor](https://github.com/abap-documents/app-pdf-form-editor) provides
the browser bootstrap and webpack configuration (MIT, see web/LICENSE).
The ABAP runs in the tab using an in-memory database. OpenUI5 loads from
its CDN. Use sample data and download any results before refreshing.

With Node.js 22 and Git installed, run the following from the repository root.

```sh
cd web
npm ci
npm run build
npx playwright install chromium
npm test
npm run serve
```

The build scripts, the webpack configuration and the browser entry of the page come from [`@abap-documents/tools`](https://github.com/abap-documents/.github/tree/main/tools/app), which both `package.json` files name by commit.

## Document tools

[Studio](https://abap-documents.github.io/app-document-studio/) · [Guides](https://abap-documents.github.io/docs/) · [Templates](https://github.com/abap-documents/templates)

The shared workflows check Standard ABAP 7.50 syntax, transpiled unit tests and Chromium. SAP runtime compatibility and physical output remain unverified.

### ABAP versions

The compatibility workflow checks Cloud syntax and rewrites a copy for Standard ABAP 7.02. Run `npm ci && npm run prepare:deps && npx adoc-app-compat` locally. Use the generated `702` branch with the corresponding [dependency revisions](.github/702.json) on older systems. Syntax checks do not verify SAP activation, UI5 runtime or platform-specific APIs.

Open a [business template](https://github.com/abap-documents/templates/tree/main/word) for a quotation, order confirmation or pro forma invoice. The editor recognizes COMPANY and the T_ITEMS loop. Set the customer, note and item rows in the delivery panel. Company, street and document number are editable too. The sample uses EUR and a fixed city and date. Use the exported ABAP type with your own business data before sending a document.

Open this editor from a [Studio project](https://abap-documents.github.io/app-document-studio/projects.html) on the same origin. The editor consumes the transfer once in the same tab. Use synthetic data only. Return to Studio to change the source project.

Use neutral placeholder images. Replaced source images stay in the Word archive.

### Return to Studio

Return processed editor fields to the originating Studio project.

Use Preview or another editor action before choosing Return snapshot to Studio. The browser sends the latest processed field values back to the same tab, not an uploaded file. Save a project revision there. The standalone editor never creates a return transfer.

### Tools menu

The browser demo has a tools menu, navigation between editors and local text undo and redo.

Use Alt+M to open the menu, on a Mac the Option key. Alt+Z and Alt+Y step through the last 50 text input events on still-mounted fields. Re-rendered controls, files and server actions are outside that history. Process the edited data with Preview before returning to Studio. Menu links open separate tabs.
