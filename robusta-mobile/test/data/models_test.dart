import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/data/models/cart.dart';
import 'package:robustamobile/data/models/menu.dart';
import 'package:robustamobile/data/models/order.dart';
import 'package:robustamobile/data/models/paged.dart';
import 'package:robustamobile/data/models/profile.dart';

void main() {
  test('GuestSession and SessionInfo parse the guest endpoints', () {
    final g = GuestSession.fromJson({
      'token': 'eyJ',
      'tokenType': 'Bearer',
      'expiresIn': 2592000,
      'kind': 'guest',
      'guestId': '0b6f',
    });
    expect(g.token, 'eyJ');
    expect(g.guestId, '0b6f');

    final guest = SessionInfo.fromJson({'kind': 'guest'});
    expect(guest.isGuest, isTrue);

    final customer = SessionInfo.fromJson({
      'kind': 'customer',
      'profile': {'id': '1', 'phone': '998917778899', 'fullName': 'Aziza'},
    });
    expect(customer.isGuest, isFalse);
    expect(customer.profile!.fullName, 'Aziza');
  });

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
        'profileComplete': false,
        'createdAt': '2026-09-20T00:00:00Z',
      },
    });
    expect(s.isNewUser, isTrue);
    expect(s.profileComplete, isFalse);
    expect(s.profile.birthDate, isNull);
  });

  test('OtpRequestResult carries devCode only when the server sends it', () {
    final dev = OtpRequestResult.fromJson({
      'ok': true,
      'expiresInSeconds': 120,
      'resendAfterSeconds': 60,
      'devCode': '163549',
    });
    expect(dev.devCode, '163549');

    final prod = OtpRequestResult.fromJson({
      'ok': true,
      'expiresInSeconds': 120,
      'resendAfterSeconds': 60,
    });
    expect(prod.devCode, isNull);
  });

  test('ProfileInput sends fullName, and birthDate only when given', () {
    expect(
      const ProfileInput(
        fullName: 'Aziza Karimova',
        birthDate: '1998-05-14',
      ).toJson(),
      {'fullName': 'Aziza Karimova', 'birthDate': '1998-05-14'},
    );
    expect(const ProfileInput(fullName: 'Aziza Karimova').toJson(), {
      'fullName': 'Aziza Karimova',
    });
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

  test('Cart.branch and canOrder — docs/mobile-cart-branch.md', () {
    final lines = [
      {
        'menuItemId': 'flat-white',
        'name': 'Flat White',
        'price': 4.75,
        'qty': 1,
        'lineTotal': 4.75,
        'imageUrl': '',
      },
    ];
    Map<String, dynamic> cartJson({Map<String, dynamic>? branch}) => {
      'branchId': branch?['id'],
      'branch': branch,
      'lines': lines,
      'total': 4.75,
      'removed': [],
    };
    const branch = {
      'id': 'old-town',
      'name': 'Old Town',
      'address': 'Mill Lane 1',
      'opensAt': '08:00',
      'closesAt': '22:00',
      'isOpen': false,
    };

    // No branch chosen yet: nothing to order against.
    final noBranch = Cart.fromJson(cartJson());
    expect(noBranch.branch, isNull);
    expect(noBranch.canOrder, isFalse);

    // Chosen, but closed: still cannot order.
    final closed = Cart.fromJson(cartJson(branch: branch));
    expect(closed.branch!.name, 'Old Town');
    expect(closed.canOrder, isFalse);

    // Open: ready to order.
    final open = Cart.fromJson(cartJson(branch: {...branch, 'isOpen': true}));
    expect(open.canOrder, isTrue);
  });

  test('OrderStatus.parse maps the wire values', () {
    expect(OrderStatus.parse('new'), OrderStatus.newOrder);
    expect(OrderStatus.parse('cancelled').isFinal, isTrue);
    expect(OrderStatus.parse('pending'), OrderStatus.pending);
    expect(OrderStatus.pending.isFinal, isFalse);
  });

  test('Order acceptance fields — docs/mobile-order-acceptance.md', () {
    Order parse(Map<String, dynamic> extra) => Order.fromJson({
      'id': 1271,
      'branchId': 'mill-lane',
      'branchName': 'Mill Lane',
      'lines': [],
      'total': 9.5,
      ...extra,
    });

    final pending = parse({
      'status': 'pending',
      'acceptBy': '2026-09-28T18:04:07.960Z',
      'acceptedAt': null,
      'cancelReason': null,
    });
    expect(pending.status, OrderStatus.pending);
    expect(pending.acceptBy, DateTime.utc(2026, 9, 28, 18, 4, 7, 960));
    expect(pending.notAccepted, isFalse);

    for (final reason in ['declined', 'timeout']) {
      expect(
        parse({'status': 'cancelled', 'cancelReason': reason}).notAccepted,
        isTrue,
      );
    }
    // Cancelled after being accepted, or an old order without a reason.
    expect(
      parse({'status': 'cancelled', 'cancelReason': 'staff'}).notAccepted,
      isFalse,
    );
    expect(parse({'status': 'cancelled'}).cancelReason, isNull);
  });
}
