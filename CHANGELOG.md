# Changes

## 0.5.1

English only. The tools menu has no language button and no German texts. Its HTML link opens the email frame of the Text Block Editor.

The tools menu also opens with the Option key of a Mac: Option+M, Z and Y arrive there as µ, Ω and ¥, and the menu, undo and redo did not answer. The tools package is taken at the commit with that change; there `adoc-app-deps` also stops when `package.json` and `web/package.json` name it at different commits, and the unit tests no longer run the copy of `src` a page build left in `.deps`.

A delivery logo for a template without delivery data no longer costs the field values. The logo switched the template to delivery data, the values typed for its fields were dropped, and Preview went on reporting "unresolved placeholders". The logo is still refused with that message; the template keeps its values and mode.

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
