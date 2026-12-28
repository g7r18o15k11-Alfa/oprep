import 'cloud_service.dart' show GroupInfo;

/// एक चैट: साधारण ग्रुप (`groups/{gid}`) या शिक्षक का ग्रुप (`batches/{bid}`)। संदेश दोनों में `messages/` में, एक जैसे।
/// कौन लिखे/हटाए, यह यहाँ केवल दिखाने के लिए है; असली रोक firestore.rules में है।
class ChatRoom {
  const ChatRoom({required this.col, required this.id, required this.title, required this.owner, this.myName, this.ownerOnly = false, this.frozen = false, this.ownerTag = false, this.atNames = false});

  ChatRoom.group(GroupInfo g) : this(col: 'groups', id: g.id, title: g.name, owner: g.host, atNames: true);

  /// शिक्षक का ग्रुप। [myName] = members/{uid}.name (शिक्षक के लिए tname); [say] = batches/{bid}.say; [active] = शिक्षक का पैक चालू
  const ChatRoom.batch({required String id, required String title, required String owner, required String myName, String say = 'all', bool active = true})
      : this(col: 'batches', id: id, title: title, owner: owner, myName: myName, ownerOnly: say == 'owner', frozen: !active, ownerTag: true);

  final String col, id, title, owner;

  /// संदेश के साथ जाने वाला मेरा नाम (null = मेरा username)
  final String? myName;

  /// केवल मालिक (शिक्षक) लिखे
  final bool ownerOnly;

  /// पुरानी चैट पढ़ी जा सके, नया संदेश न जाए
  final bool frozen;

  /// मालिक के नाम के आगे "शिक्षक"
  final bool ownerTag;

  /// नाम के आगे "@" (username)
  final bool atNames;

  String get path => '$col/$id';
  bool get isGroup => col == 'groups';
  bool canWrite(String? uid) => !frozen && (!ownerOnly || uid == owner);
  bool canDelete(String? uid, String author) => uid != null && (uid == author || uid == owner);
}
