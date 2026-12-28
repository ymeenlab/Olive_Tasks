import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/screens/validators.dart';
import 'package:todo_app/services/local_db_service.dart';

void main() {
  test('email and password rules', () {
    expect(Validators.email('demo@example.com'), isNull);
    expect(Validators.email('demo@'), isNotNull);
    expect(Validators.password('secret123'), isNull);
    expect(Validators.password('short1'), isNotNull);
    expect(Validators.password('onlyletters'), isNotNull);
    expect(Validators.confirm('secret123', 'secret124'), isNotNull);
  });

  test('title is required', () {
    expect(Validators.title('   '), isNotNull);
    expect(Validators.title('Read chapter 4'), isNull);
  });

  test('password hash depends on the salt and is repeatable', () {
    expect(hashPassword('secret123', 'a'), hashPassword('secret123', 'a'));
    expect(hashPassword('secret123', 'a'), isNot(hashPassword('secret123', 'b')));
  });
}
