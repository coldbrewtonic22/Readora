abstract final class FirestorePaths {
  static const users = 'users';
  static String user(String uid) => 'users/$uid';
  static String books(String uid) => 'users/$uid/books';
  static String entries(String uid) => 'users/$uid/entries';
  static String sessions(String uid) => 'users/$uid/sessions';
  static String checkins(String uid) => 'users/$uid/checkins';
  static const catalog = 'catalog';
  static const genres = 'genres';
  static const tags = 'tags';
  static const tagOrders = 'tagOrders';
  static const devices = 'devices';
  static const communityProfiles = 'communityProfiles';
  static const familyLinks = 'familyLinks';
  static const familyInvites = 'familyInvites';
  static String familyCorner(String uid) => 'familyCorners/$uid';
  static String familyReminderItems(String uid) => 'familyReminders/$uid/items';
  static const communityPosts = 'communityPosts';
  static String communityFollow(String target, String follower) =>
      '$communityProfiles/$target/followers/$follower';
  static String communityComments(String post) =>
      '$communityPosts/$post/comments';
  static String communityReaction(String post, String uid) =>
      '$communityPosts/$post/reactions/$uid';
}
