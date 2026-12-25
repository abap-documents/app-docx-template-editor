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
             name TYPE string,
             value TYPE string,
           END OF ty_field.
    DATA mt_fields TYPE STANDARD TABLE OF ty_field WITH DEFAULT KEY.
    DATA mv_preview TYPE string.
    DATA mv_original TYPE string.
    DATA mv_markers TYPE string.
    DATA mv_upload TYPE string.
    DATA mv_filename TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    DATA mv_code TYPE string.
    DATA logo TYPE xstring.
    DATA template TYPE xstring.
    DATA document TYPE xstring.
    METHODS example.
    METHODS refresh.
    METHODS view_display.
    METHODS download IMPORTING content TYPE xstring mime TYPE string filename TYPE string.

ENDCLASS.

CLASS z2ui5_cl_docx_editor IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    me->client = client.
    DATA event TYPE string.
    event = client->get_event( ).
    TRY.
        IF client->check_on_init( ) IS NOT INITIAL OR event = `EXAMPLE`.
          CLEAR: mv_delivery, logo.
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
          IF strlen( mv_upload ) > 4000000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a logo under 2 MB.`.
          ENDIF.
          logo = z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ).
          mv_delivery = abap_true.
        ENDIF.
        IF event = `UPLOAD`.
          IF strlen( mv_upload ) > 14000000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a file smaller than 10 MB.`.
          ENDIF.
          CLEAR: mt_fields, logo, mv_delivery.
          template = z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ).
        ENDIF.
        mv_type = `Success`.
        " Downloads always use the current input, even without a prior preview.
        refresh( ).
        IF mv_type <> `Error`.
          IF event = `CODE`.
            download( content = z2ui5_cl_utk_util_context=>conv_get_xstring_by_string( mv_code ) mime = `text/plain` filename = `fields.abap` ).
          ENDIF.
          IF event = `TEMPLATE`.
            download( content = template
                      mime = `application/vnd.openxmlformats-officedocument.wordprocessingml.document` filename = `template.docx` ).
          ENDIF.
          IF event = `DOCX` AND mv_type = `Success`.
            download( content = document
                      mime = `application/vnd.openxmlformats-officedocument.wordprocessingml.document` filename = `filled.docx` ).
          ENDIF.
        ENDIF.
        DATA error TYPE REF TO cx_root.
      CATCH cx_root INTO error.
        mv_type = `Error`.
        mv_status = error->get_text( ).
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
    DATA temp3 LIKE mt_fields.
    CLEAR temp3.
    DATA temp4 LIKE LINE OF temp3.
    temp4-name = `CUSTOMER`.
    temp4-value = `Alex Miller`.
    INSERT temp4 INTO TABLE temp3.
    temp4-name = `ORDER_ID`.
    temp4-value = `4711`.
    INSERT temp4 INTO TABLE temp3.
    temp4-name = `LOCATION`.
    temp4-value = `Dock 4`.
    INSERT temp4 INTO TABLE temp3.
    mt_fields = temp3.
  ENDMETHOD.

  METHOD refresh.
    DATA names TYPE string_table.
    DATA fields TYPE STANDARD TABLE OF ty_field WITH DEFAULT KEY.
    DATA markers TYPE string_table.
    DATA unsupported TYPE abap_bool.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CLEAR: document, mv_preview, mv_original, mv_markers.
    DATA reader TYPE REF TO zabapdoc_cl_adoc_docx_reader.
    reader = zabapdoc_cl_adoc_docx=>read( template ).
    mv_original = reader->text( ).
    DATA tags TYPE zabapdoc_cl_adoc_docx_reader=>ty_t_placeholder.
    tags = reader->placeholders( ).
    DATA tag LIKE LINE OF tags.
    LOOP AT tags INTO tag.
      DATA key TYPE string.
      key = to_upper( tag-name ).
      DATA temp5 LIKE LINE OF markers.
      temp5 = |{ tag-name }  { tag-kind }  { tag-format }|.
      INSERT temp5 INTO TABLE markers.
      IF tag-kind <> `value` OR tag-table IS NOT INITIAL OR tag-format IS NOT INITIAL OR key IS INITIAL
         OR strlen( key ) > 30 OR key CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789` OR key(1) CO `0123456789`.
        unsupported = abap_true.
        CONTINUE.
      ENDIF.
      DATA temp6 LIKE sy-subrc.
      DATA temp7 LIKE sy-tabix.
      temp7 = sy-tabix.
      READ TABLE fields WITH KEY name = key TRANSPORTING NO FIELDS.
      temp6 = sy-subrc.
      sy-tabix = temp7.
      IF NOT temp6 = 0.
        INSERT key INTO TABLE names.
        DATA temp8 TYPE z2ui5_cl_docx_editor=>ty_field.
        CLEAR temp8.
        temp8-name = key.
        DATA temp1 TYPE z2ui5_cl_docx_editor=>ty_field-value.
        CLEAR temp1.
        DATA temp2 TYPE z2ui5_cl_docx_editor=>ty_field.
        READ TABLE mt_fields INTO temp2 WITH KEY name = key.
        IF sy-subrc = 0.
          temp1 = temp2-value.
        ENDIF.
        temp8-value = temp1.
        INSERT temp8 INTO TABLE fields.
      ENDIF.
    ENDLOOP.
    mt_fields = fields.
    mv_markers = concat_lines_of( table = markers sep = |\n| ).
    CLEAR mv_code.
    DATA temp9 LIKE sy-subrc.
    DATA temp10 LIKE sy-tabix.
    temp10 = sy-tabix.
    READ TABLE fields WITH KEY name = `COMPANY` TRANSPORTING NO FIELDS.
    temp9 = sy-subrc.
    sy-tabix = temp10.
    DATA temp3 LIKE sy-subrc.
    DATA temp4 LIKE sy-subrc.
    DATA temp12 LIKE sy-tabix.
    IF temp9 = 0.
      temp4 = sy-subrc.
      temp12 = sy-tabix.
      READ TABLE tags WITH KEY name = `T_ITEMS` TRANSPORTING NO FIELDS.
      temp3 = sy-subrc.
      sy-subrc = temp4.
      sy-tabix = temp12.
    ENDIF.
    IF temp9 = 0 AND temp3 = 0.
      TYPES: BEGIN OF ty_item,
               position TYPE string,
               number TYPE string,
               name TYPE string,
               quantity TYPE string,
               amount TYPE p LENGTH 12 DECIMALS 2,
               currency TYPE c LENGTH 5,
             END OF ty_item,
             BEGIN OF ty_order,
               name TYPE string,
               street TYPE string,
               city TYPE string,
               sender TYPE string,
               company TYPE string,
               date TYPE d,
               number TYPE string,
               currency TYPE c LENGTH 5,
               total TYPE p LENGTH 12 DECIMALS 2,
               note TYPE string,
               t_items TYPE STANDARD TABLE OF ty_item WITH DEFAULT KEY,
             END OF ty_order.
      DATA temp11 TYPE ty_order.
      CLEAR temp11.
      temp11-name = mv_customer.
      temp11-street = mv_address.
      temp11-city = `10115 Berlin`.
      temp11-sender = mv_company.
      temp11-company = mv_company.
      temp11-date = `20261222`.
      temp11-number = mv_number.
      temp11-currency = `EUR`.
      temp11-note = mv_note.
      DATA order LIKE temp11.
      order = temp11.
      DATA rows TYPE string_table.
      DATA parts TYPE string_table.
      SPLIT mv_rows AT |\n| INTO TABLE rows.
      IF rows IS INITIAL OR lines( rows ) > 100.
        RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Enter 1 to 100 order items.`.
      ENDIF.
      DATA line LIKE LINE OF rows.
      LOOP AT rows INTO line.
        DATA idx LIKE sy-tabix.
        idx = sy-tabix.
        SPLIT line AT `;` INTO TABLE parts.
        FIELD-SYMBOLS <temp12> LIKE LINE OF parts.
        DATA temp13 LIKE sy-tabix.
        IF NOT ( lines( parts ) <> 4 ).
          temp13 = sy-tabix.
          READ TABLE parts INDEX 4 ASSIGNING <temp12>.
          sy-tabix = temp13.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
        ENDIF.
        IF lines( parts ) <> 4 OR <temp12> IS INITIAL.
          RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Use material;name;quantity;amount per row.`.
        ENDIF.
        DATA temp14 TYPE ty_item.
        CLEAR temp14.
        temp14-position = |{ idx }|.
        FIELD-SYMBOLS <temp13> LIKE LINE OF parts.
        DATA temp16 LIKE sy-tabix.
        temp16 = sy-tabix.
        READ TABLE parts INDEX 1 ASSIGNING <temp13>.
        sy-tabix = temp16.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp14-number = <temp13>.
        FIELD-SYMBOLS <temp17> LIKE LINE OF parts.
        DATA temp18 LIKE sy-tabix.
        temp18 = sy-tabix.
        READ TABLE parts INDEX 2 ASSIGNING <temp17>.
        sy-tabix = temp18.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp14-name = <temp17>.
        FIELD-SYMBOLS <temp19> LIKE LINE OF parts.
        DATA temp20 LIKE sy-tabix.
        temp20 = sy-tabix.
        READ TABLE parts INDEX 3 ASSIGNING <temp19>.
        sy-tabix = temp20.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp14-quantity = <temp19>.
        FIELD-SYMBOLS <temp21> LIKE LINE OF parts.
        DATA temp22 LIKE sy-tabix.
        temp22 = sy-tabix.
        READ TABLE parts INDEX 4 ASSIGNING <temp21>.
        sy-tabix = temp22.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp14-amount = <temp21>.
        temp14-currency = order-currency.
        DATA item LIKE temp14.
        item = temp14.
        INSERT item INTO TABLE order-t_items.
        order-total = order-total + item-amount.
      ENDLOOP.
      CLEAR mt_fields.
      document = zabapdoc_cl_adoc_docx=>fill_strict( template = template data = order ).
      mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
      mv_status = |Business template / { lines( rows ) } items / { order-total } EUR / sample address and number|.
      mv_code = `TYPES: BEGIN OF ty_item, position TYPE string, number TYPE string, name TYPE string, quantity TYPE string, amount TYPE p LENGTH 12 DECIMALS 2, currency TYPE c LENGTH 5, END OF ty_item,`
             && |\n| && `BEGIN OF ty_order, name TYPE string, street TYPE string, city TYPE string, sender TYPE string, company TYPE string, date TYPE d, number TYPE string,`
             && |\n| && `currency TYPE c LENGTH 5, total TYPE p LENGTH 12 DECIMALS 2, note TYPE string, t_items TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY, END OF ty_order.`.
      RETURN.
    ENDIF.
    IF mv_delivery = abap_true.
      TYPES BEGIN OF ty_delivery.
      INCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.
      TYPES logo TYPE xstring.
      TYPES END OF ty_delivery.
      DATA temp15 TYPE ty_delivery.
      CLEAR temp15.
      MOVE-CORRESPONDING zabapdoc_cl_adoc_docx_demo=>data( ) TO temp15.
      DATA delivery LIKE temp15.
      delivery = temp15.
      delivery-customer-name = mv_customer.
      delivery-number = mv_number.
      delivery-note = mv_note.
      delivery-logo = logo.
      CLEAR mt_fields.
      document = zabapdoc_cl_adoc_docx=>fill_strict( template = template data = delivery ).
      mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
      mv_status = |Delivery / { lines( delivery-t_items ) } sample items|.
      mv_code = |TYPES BEGIN OF ty_delivery.\nINCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.\nTYPES logo TYPE xstring.\nTYPES END OF ty_delivery.|.
      RETURN.
    ENDIF.
    IF unsupported = abap_true OR names IS INITIAL OR lines( names ) > 200.
      mv_type = `Error`.
      mv_status = `Use 1 to 200 plain text fields like {NAME}. Nested fields, formats, loops, pictures and conditions are inspection only.`.
      RETURN.
    ENDIF.
    mv_code = `TYPES BEGIN OF ty_fields.`.
    DATA component LIKE LINE OF names.
    LOOP AT names INTO component.
      mv_code = mv_code && |\nTYPES { component } TYPE string.|.
    ENDLOOP.
    mv_code = mv_code && |\nTYPES END OF ty_fields.|.
    DATA buffer TYPE REF TO data.
    buffer = z2ui5_cl_utk_util_context=>rtti_create_tab_by_names( names ).
    ASSIGN buffer->* TO <rows>.
    FIELD-SYMBOLS <row> TYPE any.
    APPEND INITIAL LINE TO <rows> ASSIGNING <row>.
    DATA empty TYPE i.
    empty = 0.
    DATA field LIKE LINE OF fields.
    LOOP AT fields INTO field.
      FIELD-SYMBOLS <value> TYPE any.
      ASSIGN COMPONENT field-name OF STRUCTURE <row> TO <value>.
      <value> = field-value.
      IF field-value IS INITIAL.
        empty = empty + 1.
      ENDIF.
    ENDLOOP.
    DATA filled TYPE REF TO zabapdoc_cl_adoc_docx_tpl.
    filled = zabapdoc_cl_adoc_docx=>fill_with_log( template = template data = <row> ).
    IF filled->missing( ) IS NOT INITIAL.
      mv_type = `Error`.
      mv_status = `Unresolved fields: ` && concat_lines_of( table = filled->missing( ) sep = `, ` ).
      RETURN.
    ENDIF.
    document = filled->document( ).
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    IF empty > 0.
      mv_type = `Warning`.
      mv_status = |{ empty } empty fields. Supply every value before downloading the document.|.
    ELSE.
      mv_status = |{ lines( names ) } fields filled. The Word file retains the template formatting.|.
    ENDIF.
  ENDMETHOD.

  METHOD download.
    DATA uri TYPE string.
    uri = |data:{ mime };base64,{ z2ui5_cl_utk_util_context=>conv_encode_x_base64( content ) }|.
    DATA temp16 TYPE string_table.
    CLEAR temp16.
    INSERT uri INTO TABLE temp16.
    INSERT filename INTO TABLE temp16.
    client->follow_up_action( val = z2ui5_if_client=>cs_event-download_b64_file
                              t_arg = temp16 ).
  ENDMETHOD.

  METHOD view_display.
    DATA view TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA page TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA node TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA bar TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA body TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA grid TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA left TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA right TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA list TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA cell TYPE REF TO z2ui5_cl_ui5_view_builder.

    view = z2ui5_cl_ui5_view_builder=>factory( )->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns` v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns:l` v = `sap.ui.layout`
        )->a( n = `xmlns:z2ui5` v = `z2ui5.cc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `height` v = `100%` ).
    page = view->ele( `Page`
        )->a( n = `title` v = `Word Template Editor`
        )->a( n = `showNavButton` b = client->check_app_prev_stack( )
        )->a( n = `navButtonPress` v = client->_event_nav_app_leave( ) ).
    node = page->ele( `subHeader` ).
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
    body = page->ele( `VBox`
        )->a( n = `class` v = `sapUiResponsiveContentPadding` ).
    body->tag( `MessageStrip`
        )->a( n = `text` v = client->_bind( mv_status )
        )->a( n = `type` v = client->_bind( mv_type )
        )->a( n = `showIcon` v = `true`
        )->a( n = `class` v = `sapUiSmallMarginBottom` ).
    grid = body->ele( n = `Grid` ns = `l`
        )->a( n = `defaultSpan` v = `XL6 L6 M12 S12`
        )->a( n = `hSpacing` v = `1`
        )->a( n = `vSpacing` v = `1`
        )->a( n = `containerQuery` v = `true` ).
    left = grid->ele( `Panel`
        )->a( n = `headerText` v = `Template fields` ).
    right = grid->ele( `Panel`
        )->a( n = `headerText` v = `Document text` ).
    left->tag( `Text`
        )->a( n = `text` v = `Open a DOCX with simple text placeholders or download the sample template.` ).
    list = left->ele( `Table`
        )->a( n = `items` v = client->_bind( mt_fields )
        )->a( n = `noDataText` v = `No entries`
        )->a( n = `growing` v = `true`
        )->a( n = `growingThreshold` v = `30` ).
    node = list->ele( `columns` ).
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
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    left->tag( `TextArea`
        )->a( n = `value` v = client->_bind( mv_markers )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `5`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Filled preview`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `value` v = client->_bind( mv_preview )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `12`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Original template`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `value` v = client->_bind( mv_original )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `8`
        )->a( n = `editable` v = `false` ).

    node = body->ele( `Panel` )->a( n = `headerText` v = `Delivery template with repeating items and optional note` ).
    node->tag( `Link` )->a( n = `text` v = `Quotation, order confirmation and pro forma templates` )->a( n = `href` v = `https://github.com/abap-documents/templates/tree/main/word` )->a( n = `target` v = `_blank` ).
    node->tag( `Text` )->a( n = `text` v = `Business templates use sample addresses and EUR. Enter material, name, quantity and amount separated by semicolons.` ).
    node->tag( `TextArea` )->a( n = `value` v = client->_bind( mv_rows ) )->a( n = `width` v = `100%` ).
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
