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
    DATA with_delivery LIKE mv_delivery.
    with_delivery = mv_delivery.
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
    DATA temp5 LIKE mt_fields.
    CLEAR temp5.
    DATA temp6 LIKE LINE OF temp5.
    temp6-name = `CUSTOMER`.
    temp6-value = `Alex Miller`.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `ORDER_ID`.
    temp6-value = `4711`.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `LOCATION`.
    temp6-value = `Dock 4`.
    INSERT temp6 INTO TABLE temp5.
    mt_fields = temp5.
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
      DATA temp7 LIKE LINE OF markers.
      temp7 = |{ tag-name }  { tag-kind }  { tag-format }|.
      INSERT temp7 INTO TABLE markers.
      IF tag-kind <> `value` OR tag-table IS NOT INITIAL OR tag-format IS NOT INITIAL OR key IS INITIAL
         OR strlen( key ) > 30 OR key CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789` OR key(1) CO `0123456789`.
        unsupported = abap_true.
        CONTINUE.
      ENDIF.
      DATA temp8 LIKE sy-subrc.
      DATA temp9 LIKE sy-tabix.
      temp9 = sy-tabix.
      READ TABLE fields WITH KEY name = key TRANSPORTING NO FIELDS.
      temp8 = sy-subrc.
      sy-tabix = temp9.
      IF NOT temp8 = 0.
        INSERT key INTO TABLE names.
        DATA temp10 TYPE z2ui5_cl_docx_editor=>ty_field.
        CLEAR temp10.
        temp10-name = key.
        DATA temp1 TYPE z2ui5_cl_docx_editor=>ty_field-value.
        CLEAR temp1.
        DATA temp2 TYPE z2ui5_cl_docx_editor=>ty_field.
        READ TABLE mt_fields INTO temp2 WITH KEY name = key.
        IF sy-subrc = 0.
          temp1 = temp2-value.
        ENDIF.
        temp10-value = temp1.
        INSERT temp10 INTO TABLE fields.
      ENDIF.
    ENDLOOP.
    mt_fields = fields.
    mv_markers = concat_lines_of( table = markers sep = |\n| ).
    CLEAR mv_code.
    DATA temp11 LIKE sy-subrc.
    DATA temp12 LIKE sy-tabix.
    temp12 = sy-tabix.
    READ TABLE fields WITH KEY name = `COMPANY` TRANSPORTING NO FIELDS.
    temp11 = sy-subrc.
    sy-tabix = temp12.
    DATA temp3 LIKE sy-subrc.
    DATA temp4 LIKE sy-subrc.
    DATA temp5 LIKE sy-tabix.
    IF temp11 = 0.
      temp4 = sy-subrc.
      temp5 = sy-tabix.
      READ TABLE tags WITH KEY name = `T_ITEMS` TRANSPORTING NO FIELDS.
      temp3 = sy-subrc.
      sy-subrc = temp4.
      sy-tabix = temp5.
    ENDIF.
    IF temp11 = 0 AND temp3 = 0.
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
      DATA temp13 TYPE ty_order.
      CLEAR temp13.
      temp13-name = mv_customer.
      temp13-street = mv_address.
      temp13-city = `10115 Berlin`.
      temp13-sender = mv_company.
      temp13-company = mv_company.
      temp13-date = `20261222`.
      temp13-number = mv_number.
      temp13-currency = `EUR`.
      temp13-note = mv_note.
      DATA order LIKE temp13.
      order = temp13.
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
        FIELD-SYMBOLS <temp14> LIKE LINE OF parts.
        DATA temp15 LIKE sy-tabix.
        IF NOT ( lines( parts ) <> 4 ).
          temp15 = sy-tabix.
          READ TABLE parts INDEX 4 ASSIGNING <temp14>.
          sy-tabix = temp15.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
        ENDIF.
        IF lines( parts ) <> 4 OR <temp14> IS INITIAL.
          RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Use material;name;quantity;amount per row.`.
        ENDIF.
        DATA temp16 TYPE ty_item.
        CLEAR temp16.
        temp16-position = |{ idx }|.
        FIELD-SYMBOLS <temp6> LIKE LINE OF parts.
        DATA temp14 LIKE sy-tabix.
        temp14 = sy-tabix.
        READ TABLE parts INDEX 1 ASSIGNING <temp6>.
        sy-tabix = temp14.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp16-number = <temp6>.
        FIELD-SYMBOLS <temp15> LIKE LINE OF parts.
        DATA temp18 LIKE sy-tabix.
        temp18 = sy-tabix.
        READ TABLE parts INDEX 2 ASSIGNING <temp15>.
        sy-tabix = temp18.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp16-name = <temp15>.
        FIELD-SYMBOLS <temp19> LIKE LINE OF parts.
        DATA temp20 LIKE sy-tabix.
        temp20 = sy-tabix.
        READ TABLE parts INDEX 3 ASSIGNING <temp19>.
        sy-tabix = temp20.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp16-quantity = <temp19>.
        FIELD-SYMBOLS <temp21> LIKE LINE OF parts.
        DATA temp22 LIKE sy-tabix.
        temp22 = sy-tabix.
        READ TABLE parts INDEX 4 ASSIGNING <temp21>.
        sy-tabix = temp22.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        temp16-amount = <temp21>.
        temp16-currency = order-currency.
        DATA item LIKE temp16.
        item = temp16.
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
      DATA temp17 TYPE ty_delivery.
      CLEAR temp17.
      MOVE-CORRESPONDING zabapdoc_cl_adoc_docx_demo=>data( ) TO temp17.
      DATA delivery LIKE temp17.
      delivery = temp17.
      delivery-customer-name = mv_customer.
      delivery-number = mv_number.
      delivery-note = mv_note.
      delivery-logo = logo.
      document = zabapdoc_cl_adoc_docx=>fill_strict( template = template data = delivery ).
      " only now: the values stay when the template does not take delivery data
      CLEAR mt_fields.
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
    DATA temp18 TYPE string_table.
    CLEAR temp18.
    INSERT uri INTO TABLE temp18.
    INSERT filename INTO TABLE temp18.
    client->follow_up_action( val = z2ui5_if_client=>cs_event-download_b64_file
                              t_arg = temp18 ).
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
