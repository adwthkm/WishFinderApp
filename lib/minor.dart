import 'clock.dart';
import 'models.dart';

/// The age at which every feature unlocks.
const int kAdultAge = 18;

/// True while the person is under [kAdultAge] (by the in-app date).
bool isMinorUser(AppUser u) => !isAtLeastAge(u.dob, kAdultAge);

/// The same check for a date of birth (the sign-up form).
bool isMinorDob(DateTime dob) => !isAtLeastAge(dob, kAdultAge);

/// What an account under 18 cannot do (shown at sign-up, in the Terms and in Help).
const List<
    (
      String,
      String
    )> kMinorLimits = [];

const String kMinorChatMessage = 'Chat unlocks when you turn $kAdultAge.';
const String kMinorRoomMessage = 'Wish Rooms are for accounts aged $kAdultAge and over.';
const String kMinorPhotoMessage = 'Photos from your phone unlock when you turn $kAdultAge. You can use an emoji avatar.';
