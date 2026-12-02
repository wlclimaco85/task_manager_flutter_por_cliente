import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/customization/generic_grid/grid_form.dart';
import 'package:task_manager_flutter/customization/generic_grid/grid_models.dart';

void main() {
  testWidgets('flag snake_case abre com o valor camelCase gravado', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GridFormDialog(
          titleNew: 'Novo',
          titleEdit: 'Editar',
          fieldConfigs: [
            FieldConfig(
              label: 'Avisar',
              fieldName: 'notifica_ged_email',
              fieldType: FieldType.boolean,
              defaultValue: 'false',
            ),
          ],
          createEndpoint: '/x',
          updateEndpoint: '/x',
          editingItem: const {'id': 1, 'notificaGedEmail': true},
          idFieldName: 'id',
        ),
      ),
    ));

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });
}
