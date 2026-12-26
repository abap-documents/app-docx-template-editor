CLASS z2ui5_cl_docx_editor DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA mv_delivery TYPE abap_bool.
    DATA mv_note TYPE string.
    DATA mv_rows TYPE string.
    DATA mv_customer TYPE string.
    DATA mv_number TYPE string.
    DATA mv_company TYPE string.
    DATA mv_address TYPE string.
    DATA mv_status TYPE string.
    DATA mv_type TYPE string.
    TYPES: BEGIN OF ty_field,
             name  TYPE string,
             value TYPE string,
           END OF ty_field.
    DATA mt_fields TYPE STANDARD TABLE OF ty_field WITH DEFAULT KEY.
    DATA mv_preview TYPE string.
    DATA mv_original TYPE string.
    DATA mv_markers TYPE string.
    DATA mv_upload TYPE string.
    DATA mv_filename TYPE string.

  PROTECTED SECTION.
    TYPES: BEGIN OF ty_item,
             position TYPE string,
             number   TYPE string,
             name     TYPE string,
             quantity TYPE string,
             amount   TYPE p LENGTH 12 DECIMALS 2,
             currency TYPE c LENGTH 5,
           END OF ty_item,
           BEGIN OF ty_order,
             name     TYPE string,
             street   TYPE string,
             city     TYPE string,
             sender   TYPE string,
             company  TYPE string,
             date     TYPE d,
             number   TYPE string,
             currency TYPE c LENGTH 5,
             total    TYPE p LENGTH 12 DECIMALS 2,
             note     TYPE string,
             t_items  TYPE STANDARD TABLE OF ty_item WITH DEFAULT KEY,
           END OF ty_order.
    TYPES BEGIN OF ty_delivery.
    INCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.
    TYPES logo TYPE xstring.
    TYPES END OF ty_delivery.

    DATA client TYPE REF TO z2ui5_if_client.
    DATA mv_code TYPE string.
    DATA logo TYPE xstring.
    DATA template TYPE xstring.
    DATA document TYPE xstring.
    METHODS example.
    "! Takes an uploaded file as the template; the current one stays when the file is refused.
    METHODS open_template IMPORTING content TYPE xstring.
    "! Reads the template again and fills it with the current input.
    METHODS refresh.
    "! Fills a template with COMPANY and T_ITEMS from the item rows.
    METHODS fill_order.
    "! Fills the template with the sample delivery and the values typed for it.
    METHODS fill_delivery.
    "! Fills the plain text fields of mt_fields.
    METHODS fill_fields.
    METHODS view_display.
    METHODS download
      IMPORTING
        content  TYPE xstring
        mime     TYPE string
        filename TYPE string.

ENDCLASS.

CLASS z2ui5_cl_docx_editor IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    me->client = client.
    DATA event TYPE string.
    event = client->get_event( ).
    DATA with_delivery LIKE mv_delivery.
    with_delivery = mv_delivery.
    TRY.
        IF client->check_on_init( ) IS NOT INITIAL OR event = `EXAMPLE`.
          CLEAR: mv_delivery, mv_note, logo.
          mv_number = `4711`.
          mv_company = `ACME GmbH`.
          mv_address = `Example Street 1`.
          mv_customer = `Example AG`.
          mv_rows = |P100;Paper;2 boxes;100.00\nP200;Ink;1 unit;50.00|.
          example( ).
        ENDIF.
        IF event = `DELIVERY`.
          mv_delivery = abap_true.
          template = zabapdoc_cl_adoc_docx_demo=>template( ).
          mv_customer = `Example AG`.
          mv_note = `Thank you for your order.`.
          CLEAR: mt_fields, logo.
        ENDIF.
        IF event = `PICTURE`.
          IF strlen( mv_upload ) > 2800000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a logo smaller than 2 MB.`.
          ENDIF.
          logo = z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ).
          mv_delivery = abap_true.
        ENDIF.
        IF event = `UPLOAD`.
          IF strlen( mv_upload ) > 14000000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a file smaller than 10 MB.`.
          ENDIF.
          open_template( z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ) ).
        ENDIF.
        mv_type = `Success`.
        " Downloads always use the current input, even without a prior preview.
        refresh( ).
        IF mv_type <> `Error`.
          IF event = `CODE`.
            download( content  = z2ui5_cl_utk_util_context=>conv_get_xstring_by_string( mv_code )
                      mime     = `text/plain`
                      filename = `fields.abap` ).
          ENDIF.
          IF event = `TEMPLATE`.
            download( content  = template
                      mime     = `application/vnd.openxmlformats-officedocument.wordprocessingml.document`
                      filename = `template.docx` ).
          ENDIF.
          IF event = `DOCX` AND mv_type = `Success`.
            download( content  = document
                      mime     = `application/vnd.openxmlformats-officedocument.wordprocessingml.document`
                      filename = `filled.docx` ).
          ENDIF.
        ENDIF.
        DATA error TYPE REF TO cx_root.
      CATCH cx_root INTO error.
        mv_type = `Error`.
        mv_status = error->get_text( ).
        IF event = `PICTURE`.
          " the logo is not used: the template goes on as before
          CLEAR logo.
          mv_delivery = with_delivery.
        ENDIF.
        CLEAR: document, mv_preview, mv_original, mv_markers.
    ENDTRY.
    CLEAR: mv_upload, mv_filename.
    view_display( ).
  ENDMETHOD.

  METHOD example.
    DATA doc TYPE REF TO zabapdoc_cl_adoc_docx_doc.
    doc = zabapdoc_cl_adoc_docx=>create( ).
    doc->heading( `Order {ORDER_ID}` ).
    doc->paragraph( `Dear {CUSTOMER},` ).
    doc->paragraph( `Your order {ORDER_ID} is ready for collection at {LOCATION}.` ).
    template = doc->render( ).
    DATA temp7 LIKE mt_fields.
    CLEAR temp7.
    DATA temp8 LIKE LINE OF temp7.
    temp8-name = `CUSTOMER`.
    temp8-value = `Alex Miller`.
    INSERT temp8 INTO TABLE temp7.
    temp8-name = `ORDER_ID`.
    temp8-value = `4711`.
    INSERT temp8 INTO TABLE temp7.
    temp8-name = `LOCATION`.
    temp8-value = `Dock 4`.
    INSERT temp8 INTO TABLE temp7.
    mt_fields = temp7.
  ENDMETHOD.

  METHOD open_template.
    " raises for a file that is no Word document, before anything is replaced
    zabapdoc_cl_adoc_docx=>read( content ).
    CLEAR: mt_fields, logo, mv_delivery.
    template = content.
  ENDMETHOD.

  METHOD refresh.
    DATA fields LIKE mt_fields.
    DATA markers TYPE string_table.
    CLEAR: document, mv_preview, mv_original, mv_markers, mv_code.
    DATA unsupported LIKE abap_false.
    unsupported = abap_false.
    DATA has_items LIKE abap_false.
    has_items = abap_false.
    DATA reader TYPE REF TO zabapdoc_cl_adoc_docx_reader.
    reader = zabapdoc_cl_adoc_docx=>read( template ).
    mv_original = reader->text( ).
    DATA temp9 TYPE zabapdoc_cl_adoc_docx_reader=>ty_t_placeholder.
    temp9 = reader->placeholders( ).
    DATA tag LIKE LINE OF temp9.
    LOOP AT temp9 INTO tag.
      DATA key TYPE string.
      key = to_upper( tag-name ).
      DATA temp10 LIKE LINE OF markers.
      temp10 = |{ tag-name }  { tag-kind }  { tag-format }|.
      INSERT temp10 INTO TABLE markers.
      IF key = `T_ITEMS`.
        has_items = abap_true.
      ENDIF.
      IF tag-kind <> `value` OR tag-table IS NOT INITIAL OR tag-format IS NOT INITIAL OR key IS INITIAL
          OR strlen( key ) > 30 OR key CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789` OR key(1) CO `0123456789`.
        unsupported = abap_true.
        CONTINUE.
      ENDIF.
      DATA temp11 LIKE sy-subrc.
      READ TABLE fields WITH KEY name = key TRANSPORTING NO FIELDS.
      temp11 = sy-subrc.
      IF NOT temp11 = 0.
        DATA temp12 TYPE z2ui5_cl_docx_editor=>ty_field.
        CLEAR temp12.
        temp12-name = key.
        DATA temp1 TYPE z2ui5_cl_docx_editor=>ty_field-value.
        CLEAR temp1.
        DATA temp2 TYPE z2ui5_cl_docx_editor=>ty_field.
        READ TABLE mt_fields INTO temp2 WITH KEY name = key.
        IF sy-subrc = 0.
          temp1 = temp2-value.
        ENDIF.
        temp12-value = temp1.
        INSERT temp12 INTO TABLE fields.
      ENDIF.
    ENDLOOP.
    mt_fields = fields.
    mv_markers = concat_lines_of( table = markers
                                  sep   = |\n| ).
    DATA temp13 LIKE sy-subrc.
    IF has_items = abap_true.
      READ TABLE fields WITH KEY name = `COMPANY` TRANSPORTING NO FIELDS.
      temp13 = sy-subrc.
    ENDIF.
    IF has_items = abap_true AND temp13 = 0.
      fill_order( ).
    ELSEIF mv_delivery = abap_true.
      fill_delivery( ).
    ELSEIF unsupported = abap_true OR fields IS INITIAL OR lines( fields ) > 200.
      mv_type = `Error`.
      mv_status = `Use 1 to 200 plain text fields like {NAME}. Nested fields, formats, loops, pictures and conditions are inspection only.`.
    ELSE.
      fill_fields( ).
    ENDIF.
  ENDMETHOD.

  METHOD fill_order.
    DATA rows TYPE string_table.
    DATA parts TYPE string_table.
    DATA temp14 TYPE ty_order.
    CLEAR temp14.
    temp14-name = mv_customer.
    temp14-street = mv_address.
    temp14-city = `10115 Berlin`.
    temp14-sender = mv_company.
    temp14-company = mv_company.
    temp14-date = `20261222`.
    temp14-number = mv_number.
    temp14-currency = `EUR`.
    temp14-note = mv_note.
    DATA order LIKE temp14.
    order = temp14.
    SPLIT mv_rows AT |\n| INTO TABLE rows.
    IF rows IS INITIAL OR lines( rows ) > 100.
      RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Enter 1 to 100 order items.`.
    ENDIF.
    DATA line LIKE LINE OF rows.
    LOOP AT rows INTO line.
      DATA idx LIKE sy-tabix.
      idx = sy-tabix.
      SPLIT line AT `;` INTO TABLE parts.
      FIELD-SYMBOLS <temp15> LIKE LINE OF parts.
      DATA temp16 LIKE sy-tabix.
      IF NOT ( lines( parts ) <> 4 ).
        temp16 = sy-tabix.
        READ TABLE parts INDEX 4 ASSIGNING <temp15>.
        sy-tabix = temp16.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
      ENDIF.
      IF lines( parts ) <> 4 OR <temp15> IS INITIAL.
        RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = |Row { idx }: use material;name;quantity;amount.|.
      ENDIF.
      DATA temp17 TYPE ty_item.
      CLEAR temp17.
      temp17-position = |{ idx }|.
      FIELD-SYMBOLS <temp3> LIKE LINE OF parts.
      DATA temp4 LIKE sy-tabix.
      temp4 = sy-tabix.
      READ TABLE parts INDEX 1 ASSIGNING <temp3>.
      sy-tabix = temp4.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp17-number = <temp3>.
      FIELD-SYMBOLS <temp5> LIKE LINE OF parts.
      DATA temp6 LIKE sy-tabix.
      temp6 = sy-tabix.
      READ TABLE parts INDEX 2 ASSIGNING <temp5>.
      sy-tabix = temp6.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp17-name = <temp5>.
      FIELD-SYMBOLS <temp7> LIKE LINE OF parts.
      DATA temp8 LIKE sy-tabix.
      temp8 = sy-tabix.
      READ TABLE parts INDEX 3 ASSIGNING <temp7>.
      sy-tabix = temp8.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp17-quantity = <temp7>.
      FIELD-SYMBOLS <temp9> LIKE LINE OF parts.
      DATA temp10 LIKE sy-tabix.
      temp10 = sy-tabix.
      READ TABLE parts INDEX 4 ASSIGNING <temp9>.
      sy-tabix = temp10.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp17-amount = <temp9>.
      temp17-currency = order-currency.
      DATA item LIKE temp17.
      item = temp17.
      INSERT item INTO TABLE order-t_items.
      order-total = order-total + item-amount.
    ENDLOOP.
    CLEAR mt_fields.
    document = zabapdoc_cl_adoc_docx=>fill_strict( template = template
                                                   data     = order ).
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    mv_status = |Business template / { lines( rows ) } items / { order-total } EUR / sample city and date|.
    DATA temp18 TYPE string_table.
    CLEAR temp18.
    INSERT `TYPES: BEGIN OF ty_item, position TYPE string, number TYPE string, name TYPE string, quantity TYPE string, amount TYPE p LENGTH 12 DECIMALS 2, currency TYPE c LENGTH 5, END OF ty_item,` INTO TABLE temp18.
    INSERT `BEGIN OF ty_order, name TYPE string, street TYPE string, city TYPE string, sender TYPE string, company TYPE string, date TYPE d, number TYPE string,` INTO TABLE temp18.
    INSERT `currency TYPE c LENGTH 5, total TYPE p LENGTH 12 DECIMALS 2, note TYPE string, t_items TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY, END OF ty_order.` INTO TABLE temp18.
    mv_code = concat_lines_of(
      table = temp18
      sep   = |\n| ).
  ENDMETHOD.

  METHOD fill_delivery.
    DATA temp20 TYPE ty_delivery.
    CLEAR temp20.
    MOVE-CORRESPONDING zabapdoc_cl_adoc_docx_demo=>data( ) TO temp20.
    DATA delivery LIKE temp20.
    delivery = temp20.
    delivery-customer-name = mv_customer.
    delivery-number = mv_number.
    delivery-note = mv_note.
    delivery-logo = logo.
    document = zabapdoc_cl_adoc_docx=>fill_strict( template = template
                                                   data     = delivery ).
    " only now: the values stay when the template does not take delivery data
    CLEAR mt_fields.
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    mv_status = |Delivery / { lines( delivery-t_items ) } sample items|.
    mv_code = |TYPES BEGIN OF ty_delivery.\nINCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.\nTYPES logo TYPE xstring.\nTYPES END OF ty_delivery.|.
  ENDMETHOD.

  METHOD fill_fields.
    DATA names TYPE string_table.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    DATA empty TYPE i.
    empty = 0.
    mv_code = `TYPES BEGIN OF ty_fields.`.
    DATA field LIKE LINE OF mt_fields.
    LOOP AT mt_fields INTO field.
      INSERT field-name INTO TABLE names.
      mv_code = |{ mv_code }\nTYPES { field-name } TYPE string.|.
      IF field-value IS INITIAL.
        empty = empty + 1.
      ENDIF.
    ENDLOOP.
    mv_code = |{ mv_code }\nTYPES END OF ty_fields.|.
    DATA buffer TYPE REF TO data.
    buffer = z2ui5_cl_utk_util_context=>rtti_create_tab_by_names( names ).
    ASSIGN buffer->* TO <rows>.
    FIELD-SYMBOLS <row> TYPE any.
    INSERT INITIAL LINE INTO TABLE <rows> ASSIGNING <row>.
    LOOP AT mt_fields INTO field.
      FIELD-SYMBOLS <value> TYPE any.
      ASSIGN COMPONENT field-name OF STRUCTURE <row> TO <value>.
      IF sy-subrc = 0.
        <value> = field-value.
      ENDIF.
    ENDLOOP.
    DATA filled TYPE REF TO zabapdoc_cl_adoc_docx_tpl.
    filled = zabapdoc_cl_adoc_docx=>fill_with_log( template = template
                                                         data     = <row> ).
    DATA missing TYPE string_table.
    missing = filled->missing( ).
    IF missing IS NOT INITIAL.
      mv_type = `Error`.
      mv_status = |Unresolved fields: { concat_lines_of( table = missing
                                                         sep   = `, ` ) }|.
      RETURN.
    ENDIF.
    document = filled->document( ).
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    IF empty > 0.
      mv_type = `Warning`.
      DATA temp21 TYPE string.
      IF empty > 1.
        temp21 = `s`.
      ELSE.
        CLEAR temp21.
      ENDIF.
      mv_status = |{ empty } empty field{ temp21 }. Supply every value before downloading the document.|.
    ELSE.
      DATA temp22 TYPE string.
      IF lines( names ) > 1.
        temp22 = `s`.
      ELSE.
        CLEAR temp22.
      ENDIF.
      mv_status = |{ lines( names ) } field{ temp22 } filled. The Word file retains the template formatting.|.
    ENDIF.
  ENDMETHOD.

  METHOD download.
    DATA uri TYPE string.
    uri = |data:{ mime };base64,{ z2ui5_cl_utk_util_context=>conv_encode_x_base64( content ) }|.
    DATA temp23 TYPE string_table.
    CLEAR temp23.
    INSERT uri INTO TABLE temp23.
    INSERT filename INTO TABLE temp23.
    client->follow_up_action( val   = z2ui5_if_client=>cs_event-download_b64_file
                              t_arg = temp23 ).
  ENDMETHOD.

  METHOD view_display.
    DATA view TYPE REF TO z2ui5_cl_ui5_view_builder.
    view = z2ui5_cl_ui5_view_builder=>factory( )->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns` v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns:l` v = `sap.ui.layout`
        )->a( n = `xmlns:z2ui5` v = `z2ui5.cc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `height` v = `100%` ).
    DATA page TYPE REF TO z2ui5_cl_ui5_view_builder.
    page = view->ele( `Page`
        )->a( n = `title` v = `Word Template Editor`
        )->a( n = `showNavButton` b = client->check_app_prev_stack( )
        )->a( n = `navButtonPress` v = client->_event_nav_app_leave( ) ).
    DATA node TYPE REF TO z2ui5_cl_ui5_view_builder.
    node = page->ele( `subHeader` ).
    DATA bar TYPE REF TO z2ui5_cl_ui5_view_builder.
    bar = node->ele( `OverflowToolbar` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Example`
        )->a( n = `press` v = client->_event( `EXAMPLE` )
        )->a( n = `icon` v = `sap-icon://education` ).
    bar->tag( n = `FileUploader` ns = `z2ui5`
        )->a( n = `value` v = client->_bind( mv_upload )
        )->a( n = `path` v = client->_bind( mv_filename )
        )->a( n = `buttonText` v = `Open template`
        )->a( n = `buttonOnly` v = `true`
        )->a( n = `fileType` v = `docx`
        )->a( n = `checkDirectUpload` v = `true`
        )->a( n = `upload` v = client->_event( `UPLOAD` ) ).
    bar->tag( `Button`
        )->a( n = `text` v = `Template`
        )->a( n = `press` v = client->_event( `TEMPLATE` )
        )->a( n = `icon` v = `sap-icon://download` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Filled DOCX`
        )->a( n = `press` v = client->_event( `DOCX` )
        )->a( n = `icon` v = `sap-icon://download` ).
    bar->tag( `Button` )->a( n = `text` v = `Delivery example` )->a( n = `press` v = client->_event( `DELIVERY` ) ).
    bar->tag( `Button` )->a( n = `text` v = `ABAP` )->a( n = `press` v = client->_event( `CODE` ) ).
    bar->tag( `ToolbarSpacer` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Preview`
        )->a( n = `press` v = client->_event( `RUN` )
        )->a( n = `icon` v = `sap-icon://refresh`
        )->a( n = `type` v = `Emphasized` ).
    bar->tag( `Link` )->a( n = `text` v = `Studio` )->a( n = `href` v = `https://abap-documents.github.io/app-document-studio/` )->a( n = `target` v = `_blank` ).
    bar->tag( `Link` )->a( n = `text` v = `Docs` )->a( n = `href` v = `https://abap-documents.github.io/docs/` )->a( n = `target` v = `_blank` ).
    DATA body TYPE REF TO z2ui5_cl_ui5_view_builder.
    body = page->ele( `VBox`
        )->a( n = `class` v = `sapUiResponsiveContentPadding` ).
    body->tag( `MessageStrip`
        )->a( n = `text` v = client->_bind( mv_status )
        )->a( n = `type` v = client->_bind( mv_type )
        )->a( n = `showIcon` v = `true`
        )->a( n = `class` v = `sapUiSmallMarginBottom` ).
    DATA grid TYPE REF TO z2ui5_cl_ui5_view_builder.
    grid = body->ele( n = `Grid` ns = `l`
        )->a( n = `defaultSpan` v = `XL6 L6 M12 S12`
        )->a( n = `hSpacing` v = `1`
        )->a( n = `vSpacing` v = `1`
        )->a( n = `containerQuery` v = `true` ).
    DATA left TYPE REF TO z2ui5_cl_ui5_view_builder.
    left = grid->ele( `Panel`
        )->a( n = `headerText` v = `Template fields` ).
    DATA right TYPE REF TO z2ui5_cl_ui5_view_builder.
    right = grid->ele( `Panel`
        )->a( n = `headerText` v = `Document text` ).
    left->tag( `Text`
        )->a( n = `text` v = `Open a DOCX with simple text placeholders or download the sample template.` ).
    DATA list TYPE REF TO z2ui5_cl_ui5_view_builder.
    list = left->ele( `Table`
        )->a( n = `items` v = client->_bind( mt_fields )
        )->a( n = `noDataText` v = `No entries`
        )->a( n = `growing` v = `true`
        )->a( n = `growingThreshold` v = `30` ).
    node = list->ele( `columns` ).
    DATA cell TYPE REF TO z2ui5_cl_ui5_view_builder.
    cell = node->ele( `Column` ).
    cell->tag( `Text`
        )->a( n = `text` v = `Field` ).
    cell = node->ele( `Column`
        )->a( n = `minScreenWidth` v = `Tablet`
        )->a( n = `demandPopin` v = `true` ).
    cell->tag( `Text`
        )->a( n = `text` v = `Replacement` ).
    node = list->ele( `items` ).
    cell = node->ele( `ColumnListItem` ).
    node = cell->ele( `cells` ).
    node->tag( `Text`
        )->a( n = `text` v = `{NAME}` ).
    node->tag( `Input`
        )->a( n = `value` v = `{VALUE}` ).
    left->tag( `Label`
        )->a( n = `text` v = `Detected placeholders`
        )->a( n = `labelFor` v = `markers`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    left->tag( `TextArea`
        )->a( n = `id` v = `markers`
        )->a( n = `value` v = client->_bind( mv_markers )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `5`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Filled preview`
        )->a( n = `labelFor` v = `preview`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `id` v = `preview`
        )->a( n = `value` v = client->_bind( mv_preview )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `12`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Original template`
        )->a( n = `labelFor` v = `original`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `id` v = `original`
        )->a( n = `value` v = client->_bind( mv_original )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `8`
        )->a( n = `editable` v = `false` ).

    node = body->ele( `Panel` )->a( n = `headerText` v = `Delivery template with repeating items and optional note` ).
    node->tag( `Link` )->a( n = `text` v = `Quotation, order confirmation and pro forma templates` )->a( n = `href` v = `https://github.com/abap-documents/templates/tree/main/word` )->a( n = `target` v = `_blank` ).
    node->tag( `Text` )->a( n = `text` v = `Business templates use a sample city, a sample date and EUR. Enter material, name, quantity and amount separated by semicolons.` ).
    node->tag( `Label` )->a( n = `text` v = `Order items` )->a( n = `labelFor` v = `rows` )->a( n = `width` v = `100%` )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `TextArea` )->a( n = `id` v = `rows` )->a( n = `value` v = client->_bind( mv_rows ) )->a( n = `width` v = `100%` ).
    node->tag( `CheckBox` )->a( n = `text` v = `Use delivery data for this template` )->a( n = `selected` v = client->_bind( mv_delivery ) ).
    node->tag( `Input` )->a( n = `value` v = client->_bind( mv_number ) )->a( n = `placeholder` v = `Order number` ).
    node->tag( `Input` )->a( n = `value` v = client->_bind( mv_company ) )->a( n = `placeholder` v = `Company for business templates` ).
    node->tag( `Input` )->a( n = `value` v = client->_bind( mv_address ) )->a( n = `placeholder` v = `Street for business templates` ).
    node->tag( `Input` )->a( n = `value` v = client->_bind( mv_customer ) )->a( n = `placeholder` v = `Customer name` ).
    node->tag( `TextArea` )->a( n = `value` v = client->_bind( mv_note ) )->a( n = `width` v = `100%` )->a( n = `placeholder` v = `Paste a text block for the conditional note` ).
    node->tag( n = `FileUploader` ns = `z2ui5`
        )->a( n = `value` v = client->_bind( mv_upload )
        )->a( n = `path` v = client->_bind( mv_filename )
        )->a( n = `buttonText` v = `Delivery logo`
        )->a( n = `buttonOnly` v = `true`
        )->a( n = `fileType` v = `png,jpg,jpeg`
        )->a( n = `checkDirectUpload` v = `true`
        )->a( n = `upload` v = client->_event( `PICTURE` ) ).
    client->view_display( view->stringify( ) ).
  ENDMETHOD.
ENDCLASS.
