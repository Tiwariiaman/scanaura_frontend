class HotelRoom {
  final String id, roomNumber, roomType, status;
  final String? floor;
  final bool active;
  final double pricePerNight;
  final int capacity;
  const HotelRoom({required this.id, required this.roomNumber, required this.roomType, required this.status, this.floor, this.active = true, required this.pricePerNight, required this.capacity});
  factory HotelRoom.fromJson(Map<String, dynamic> j) => HotelRoom(
    id: j['id']?.toString() ?? '',
    roomNumber: j['roomNumber']?.toString() ?? '',
    roomType: j['roomType']?.toString() ?? '',
    floor: j['floor']?.toString(),
    active: j['active'] != false,
    status: j['status']?.toString() ?? 'AVAILABLE',
    pricePerNight: (j['pricePerNight'] as num?)?.toDouble() ?? 0,
    capacity: (j['capacity'] as num?)?.toInt() ?? 1,
  );
}

class HotelRoomType {
  final String id, name, bedConfiguration;
  final String? description;
  final double pricePerNight;
  final int capacity, bedCount, availableRooms;
  final List<String> images, facilities;
  const HotelRoomType({required this.id, required this.name, required this.bedConfiguration, this.description, required this.pricePerNight, required this.capacity, required this.bedCount, required this.availableRooms, this.images = const [], this.facilities = const []});
  factory HotelRoomType.fromJson(Map<String, dynamic> j) => HotelRoomType(
    id: j['id']?.toString() ?? '',
    name: j['name']?.toString() ?? '',
    bedConfiguration: j['bedConfiguration']?.toString() ?? '',
    description: j['description']?.toString(),
    pricePerNight: (j['pricePerNight'] as num?)?.toDouble() ?? 0,
    capacity: (j['capacity'] as num?)?.toInt() ?? 1,
    bedCount: (j['bedCount'] as num?)?.toInt() ?? 1,
    availableRooms: (j['availableRooms'] as num?)?.toInt() ?? 0,
    images: (j['images'] as List? ?? const []).map((e) => e.toString()).toList(growable: false),
    facilities: (j['facilities'] as List? ?? const []).map((e) => e.toString()).toList(growable: false),
  );
}

class HotelReservationGuest {
  final String id, name;
  final String? phone, documentType;
  final bool primaryGuest, documentUploaded;
  const HotelReservationGuest({required this.id, required this.name, this.phone, this.documentType, required this.primaryGuest, this.documentUploaded = false});
  factory HotelReservationGuest.fromJson(Map<String, dynamic> j) => HotelReservationGuest(
    id: j['id']?.toString() ?? '', name: j['name']?.toString() ?? '',
    phone: j['phone']?.toString(), documentType: j['documentType']?.toString(), primaryGuest: j['primaryGuest'] == true, documentUploaded: j['documentUploaded'] == true,
  );
}

class HotelReservation {
  final String id, referenceCode, guestName, status, checkInDate, checkOutDate, roomType;
  final String? roomNumber, guestPhone, paymentMethod, paymentStatus;
  final double quotedTotal;
  final int guestCount;
  final List<HotelReservationGuest> guests;
  const HotelReservation({required this.id, this.referenceCode = '', required this.guestName, required this.status, required this.checkInDate, required this.checkOutDate, required this.roomType, this.roomNumber, this.guestPhone, this.paymentMethod, this.paymentStatus, required this.quotedTotal, required this.guestCount, this.guests = const []});
  factory HotelReservation.fromJson(Map<String, dynamic> j) => HotelReservation(
    id: j['id']?.toString() ?? '', referenceCode: j['referenceCode']?.toString() ?? '', guestName: j['guestName']?.toString() ?? '', status: j['status']?.toString() ?? 'PENDING',
    checkInDate: j['checkInDate']?.toString() ?? '', checkOutDate: j['checkOutDate']?.toString() ?? '',
    roomType: j['roomType']?.toString() ?? '', roomNumber: j['roomNumber']?.toString(), guestPhone: j['guestPhone']?.toString(),
    paymentMethod: j['paymentMethod']?.toString(), paymentStatus: j['paymentStatus']?.toString(),
    quotedTotal: (j['quotedTotal'] as num?)?.toDouble() ?? 0,
    guestCount: (j['guestCount'] as num?)?.toInt() ?? 1,
    guests: (j['guests'] as List? ?? const []).whereType<Map>().map((e) => HotelReservationGuest.fromJson(Map<String, dynamic>.from(e))).toList(growable: false),
  );
}

class HotelSettings {
  final String checkInTime, checkOutTime;
  final bool requireGuestDocuments;
  final int earlyCheckInGraceMinutes, lateCheckOutGraceMinutes;
  final List<Map<String, dynamic>> paymentOptions;
  const HotelSettings({required this.checkInTime, required this.checkOutTime, required this.requireGuestDocuments, required this.earlyCheckInGraceMinutes, required this.lateCheckOutGraceMinutes, this.paymentOptions = const []});
  factory HotelSettings.fromJson(Map<String, dynamic> j) => HotelSettings(
    checkInTime: j['checkInTime']?.toString() ?? '12:00:00', checkOutTime: j['checkOutTime']?.toString() ?? '11:00:00',
    requireGuestDocuments: j['requireGuestDocuments'] != false,
    earlyCheckInGraceMinutes: (j['earlyCheckInGraceMinutes'] as num?)?.toInt() ?? 0,
    lateCheckOutGraceMinutes: (j['lateCheckOutGraceMinutes'] as num?)?.toInt() ?? 0,
    paymentOptions: (j['paymentOptions'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(growable: false),
  );
}
