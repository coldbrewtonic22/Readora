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
}
