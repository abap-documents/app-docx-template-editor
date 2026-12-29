CLASS ltcl_app DEFINITION DEFERRED.
CLASS z2ui5_cl_docx_editor DEFINITION LOCAL FRIENDS ltcl_app.

CLASS ltcl_app DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS example FOR TESTING.
    METHODS quotation FOR TESTING.
    METHODS reject_complex FOR TESTING.
    METHODS delivery_keeps_fields FOR TESTING.
    METHODS lower_case_markers FOR TESTING.
    METHODS wrong_item_row FOR TESTING.
    METHODS item_rows_of_a_file FOR TESTING.
    METHODS wrong_amount FOR TESTING.
    METHODS empty_field_warns FOR TESTING.
    METHODS refused_file_keeps_template FOR TESTING.
ENDCLASS.

CLASS ltcl_app IMPLEMENTATION.
  METHOD example.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_not_initial( app->mv_status ).
    cl_abap_unit_assert=>assert_equals( act = lines( app->mt_fields ) exp = 3 ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*4711*Alex Miller*Dock 4*` ).
    app->mt_fields[ name = `CUSTOMER` ]-value = `A & B`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*A & B*` ).
  ENDMETHOD.

  METHOD quotation.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    DATA(doc) = zabapdoc_cl_adoc_docx=>create( ).
    doc->paragraph( `{COMPANY}` ).
    doc->paragraph( `{#T_ITEMS}` ).
    doc->paragraph( `{NAME}` ).
    doc->paragraph( `{/T_ITEMS}` ).
    app->template = doc->render( ).
    app->mv_rows = `10;Blue paper;1 box;5.00`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Blue paper*` ).
  ENDMETHOD.

  METHOD reject_complex.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->template = zabapdoc_cl_adoc_docx_demo=>template( ).
    app->refresh( ).
    cl_abap_unit_assert=>assert_initial( app->document ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Error` ).
    app->mv_delivery = abap_true.
    app->mv_customer = `Studio customer`.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Studio customer*` ).
  ENDMETHOD.

  METHOD delivery_keeps_fields.
    " Delivery data for a template that does not take them: the values typed for it stay.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    app->mt_fields[ name = `CUSTOMER` ]-value = `Robin Smith`.
    app->mv_delivery = abap_true.
    TRY.
        app->refresh( ).
        cl_abap_unit_assert=>fail( ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    app->mv_delivery = abap_false.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Success` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*Robin Smith*` ).
  ENDMETHOD.

  METHOD lower_case_markers.
    " The library takes names in any case, so the business template is recognized in any case.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    DATA(doc) = zabapdoc_cl_adoc_docx=>create( ).
    doc->paragraph( `{company}` ).
    doc->paragraph( `{#t_items}` ).
    doc->paragraph( `{name}` ).
    doc->paragraph( `{/t_items}` ).
    app->template = doc->render( ).
    app->mv_company = `ACME GmbH`.
    app->mv_rows = `10;Blue paper;1 box;5.00`.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Success` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*ACME GmbH*Blue paper*` ).
  ENDMETHOD.

  METHOD wrong_item_row.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->mv_rows = |10;Blue paper;1 box;5.00\n20;Ink;1 unit|.
    TRY.
        app->fill_order( ).
        cl_abap_unit_assert=>fail( ).
      CATCH z2ui5_cx_utk_util_error INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*Row 2:*` ).
    ENDTRY.
    cl_abap_unit_assert=>assert_initial( app->document ).
  ENDMETHOD.

  METHOD item_rows_of_a_file.
    " Rows copied from a file end with a line break, have Windows line ends or an empty row between them.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    DATA(doc) = zabapdoc_cl_adoc_docx=>create( ).
    doc->paragraph( `{COMPANY}` ).
    doc->paragraph( `{#T_ITEMS}` ).
    doc->paragraph( `{POSITION} {NAME}` ).
    doc->paragraph( `{/T_ITEMS}` ).
    app->template = doc->render( ).
    app->mv_type = `Success`.
    app->mv_rows = |10;Blue paper;1 box;5.00\r\n\r\n20;Ink;1 unit; 2.50 \r\n|.
    app->refresh( ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Success` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_preview exp = `*1 Blue paper*2 Ink*` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_status exp = `*2 items / 7.50 EUR*` ).
  ENDMETHOD.

  METHOD wrong_amount.
    " The message names the row and what the amount looks like.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    LOOP AT VALUE string_table( ( `100,00` ) ( `ten` ) ( `1.200,50` ) ( `99999999999999999999999999` ) ) INTO DATA(amount).
      app->mv_rows = |10;Blue paper;1 box;5.00\n20;Ink;1 unit;{ amount }|.
      TRY.
          app->fill_order( ).
          cl_abap_unit_assert=>fail( amount ).
        CATCH z2ui5_cx_utk_util_error INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*Row 2:*amount*100.00*` ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD empty_field_warns.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    CLEAR app->mt_fields[ name = `LOCATION` ]-value.
    app->mv_type = `Success`.
    app->refresh( ).
    cl_abap_unit_assert=>assert_equals( act = app->mv_type exp = `Warning` ).
    cl_abap_unit_assert=>assert_char_cp( act = app->mv_status exp = `1 empty field*` ).
  ENDMETHOD.

  METHOD refused_file_keeps_template.
    DATA(app) = NEW z2ui5_cl_docx_editor( ).
    app->example( ).
    DATA(template) = app->template.
    TRY.
        app->open_template( z2ui5_cl_utk_util_context=>conv_get_xstring_by_string( `no Word file` ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zabapdoc_cx_adoc_docx_error ##NO_HANDLER.
    ENDTRY.
    cl_abap_unit_assert=>assert_equals( act = app->template exp = template ).
    cl_abap_unit_assert=>assert_equals( act = lines( app->mt_fields ) exp = 3 ).
    app->open_template( zabapdoc_cl_adoc_docx_demo=>template( ) ).
    cl_abap_unit_assert=>assert_initial( app->mt_fields ).
    cl_abap_unit_assert=>assert_equals( act = app->template exp = zabapdoc_cl_adoc_docx_demo=>template( ) ).
  ENDMETHOD.
ENDCLASS.
