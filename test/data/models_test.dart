import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/data/models/cart.dart';
import 'package:robustamobile/data/models/menu.dart';
import 'package:robustamobile/data/models/order.dart';
import 'package:robustamobile/data/models/paged.dart';
import 'package:robustamobile/data/models/profile.dart';

void main() {
  test('AuthSession parses the verify response', () {
    final s = AuthSession.fromJson({
      'token': 'eyJ',
      'tokenType': 'Bearer',
      'expiresIn': 2592000,
      'isNewUser': true,
      'profileComplete': false,
      'profile': {
        'id': '1',
        'phone': '998917778899',
        'fullName': '',
        'birthDate': null,
        'gender': null,
        'email': null,
        'preferredBranchId': null,
        'profileComplete': false,
        'createdAt': '2026-09-20T00:00:00Z',
      },
    });
    expect(s.isNewUser, isTrue);
    expect(s.profileComplete, isFalse);
    expect(s.profile.gender, isNull);
  });

  test('ProfileInput omits unset optional fields', () {
    expect(const ProfileInput(fullName: 'Aziza Karimova').toJson(), {
      'fullName': 'Aziza Karimova',
    });
    expect(
      const ProfileInput(
        fullName: 'A B',
        gender: Gender.female,
        birthDate: '1998-05-14',
      ).toJson(),
      {'fullName': 'A B', 'birthDate': '1998-05-14', 'gender': 'female'},
    );
  });

  test('MenuItem parses the documented shape, integer prices included', () {
    final m = MenuItem.fromJson({
      'id': 'flat-white',
      'name': 'Flat White',
      'category': 'Coffee',
      'price': 5,
      'description': '',
      'roast': 'Medium',
      'origin': 'Ethiopia',
      'caffeineMg': 130,
      'calories': 120,
      'prepMinutes': 4,
      'ingredients': [
        {'name': 'Espresso', 'amount': '2 shots'},
      ],
      'imageUrl': '',
    });
    expect(m.category, MenuCategory.coffee);
    expect(m.price, 5.0);
    expect(m.ingredients.single.amount, '2 shots');
  });

  test('Paged parses pagination metadata', () {
    final p = Paged.fromJson({
      'docs': [
        {
          'id': '1',
          'branchId': 'b',
          'branchName': 'B',
          'status': 'ready',
          'lines': [],
          'total': 9.5,
        },
      ],
      'page': 1,
      'limit': 25,
      'totalDocs': 1,
      'totalPages': 1,
      'hasNextPage': false,
    }, Order.fromJson);
    expect(p.docs.single.status, OrderStatus.ready);
    expect(p.hasNextPage, isFalse);
  });

  test('Cart parses lines, total and removed', () {
    final c = Cart.fromJson({
      'branchId': 'old-town',
      'lines': [
        {
          'menuItemId': 'flat-white',
          'name': 'Flat White',
          'price': 4.75,
          'qty': 2,
          'lineTotal': 9.5,
          'imageUrl': '',
        },
      ],
      'total': 9.5,
      'removed': [
        {'menuItemId': 'x', 'name': 'X', 'reason': 'not_found'},
      ],
    });
    expect(c.itemCount, 2);
    expect(c.qtyOf('flat-white'), 2);
    expect(c.removed.single.reason, RemovedReason.notFound);
  });

  test('OrderStatus.parse maps the wire values', () {
    expect(OrderStatus.parse('new'), OrderStatus.newOrder);
    expect(OrderStatus.parse('cancelled').isFinal, isTrue);
  });
}
