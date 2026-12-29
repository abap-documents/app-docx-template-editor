# Changes

## 0.5.2

Order items of a business template can be pasted from a file. The line break behind the last row, Windows line ends and empty rows between the items were refused with "Row 3: use material;name;quantity;amount.".

An amount that is no number is reported with its row and an example, `Row 2: write the amount "100,00" as a number like 100.00.`. The message was the raw text of the conversion error.

Template downloads the current template even if the editor can only inspect it. For a template with loops, pictures or conditions the button did nothing.

After an error the original template and its placeholders stay on the page. Only the filled preview is empty.

Order number, company, street, customer and note have a label. They only had a placeholder, which is gone as soon as the field is filled.

A screen reader names every field by its label, and a click on a label goes to its field. The labels stood above the fields without a connection. The field for the order items of a business template has a label now.

## 0.5.1

English only. The tools menu has no language button and no German texts. Its HTML link opens the email frame of the Text Block Editor.

The tools menu also opens with the Option key of a Mac: Option+M, Z and Y arrive there as µ, Ω and ¥, and the menu, undo and redo did not answer. The tools package is taken at the commit with that change; there `adoc-app-deps` also stops when `package.json` and `web/package.json` name it at different commits, and the unit tests no longer run the copy of `src` a page build left in `.deps`.

A delivery logo for a template without delivery data no longer costs the field values. The logo switched the template to delivery data, the values typed for its fields were dropped, and Preview went on reporting "unresolved placeholders". The logo is still refused with that message; the template keeps its values and mode.

An uploaded file that is no Word document is refused and the current template keeps its field values. Until now the broken file replaced the template, and every later action failed.

A business template is recognized with lower case markers such as {#t_items} too, as the library fills them in any case. A wrong item row is reported with its number. The logo limit is the 2 MB the message names; files up to 3 MB passed. Example also clears the note of an earlier delivery.

Built with abap-docx 0.6.1: nested blocks within one paragraph are filled, and an empty date stays empty.

## 0.5.0

Add an explicit return option for the most recently rendered document.docx in a Studio session. Use Preview first. The ordinary snapshot stays available without the file.

## 0.4.0

Add a bilingual tools menu, navigation between editors and local text undo and redo.

## 0.3.1

Mount the Studio return button after UI5 document replacement. Check the button after a project transfer in Chromium.

## 0.3.0

Return processed editor fields to the originating Studio project.

## 0.2.0

Accept temporary project data from Document Studio in the same browser tab.
