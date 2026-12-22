import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_flutter/customization/dynamic_grid_windows_screen.dart';

/// Regressao: `cliente_id` com dropdownEndpoint (Processos/Casos do Juridico) era escondido do form
/// porque o proprio nome estava em allDropdownNames e casava como "id bruto" de FK.
void main() {
  test('campo FK com dropdown proprio nao e ocultado', () {
    expect(DynamicGridWindowsScreenState.isRawFkIdField('cliente_id', {'cliente_id'}), isFalse);
  });

  test('id bruto continua oculto quando existe OUTRO dropdown para a base', () {
    expect(DynamicGridWindowsScreenState.isRawFkIdField('cidade_id', {'cidade_id', 'cidade'}), isTrue);
  });
}
