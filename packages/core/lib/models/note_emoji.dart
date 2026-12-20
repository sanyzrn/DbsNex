/// The same offline palette is used for picking and validating marks.
abstract final class NoteEmoji {
  static const fire = '🔥';
  static const quick = [fire, '❤️', '😂', '👍', '😍', '⭐'];
  // dart format off
  static const all = [
    ...quick,
    '😁', '😊', '🥰', '😎', '🤣', '😅', '😇', '🤩', '😘', '😉',
    '😋', '🤗', '🤔', '🤫', '😐', '😴', '😢', '😭', '😱', '😮',
    '🙄', '😬', '😡', '🤯', '🥳', '😌', '😔', '😤', '😜', '🙃',
    '🤓', '😷', '🤒', '😈', '💙', '💚', '💛', '🧡', '💜', '🖤',
    '💔', '💕', '💖', '💯', '👏', '🙌', '🙏', '👌', '✌️', '🤝',
    '👀', '👋', '💪', '👎', '✅', '❌', '❗', '❓', '⚠️', '📌',
    '📍', '🎯', '💡', '⚡', '✨', '🌟', '🚀', '🏆', '🎉', '🎁',
    '💎', '🔑', '🔒', '🔔', '📅', '⏰', '⏳', '📝', '📚', '📷',
    '🎨', '🎵', '🎬', '💻', '🌹', '🌱', '🌈', '☀️', '🌙', '🐱',
    '🐶', '☕', '🍕', '✈️',
  ];
  // dart format on

  static bool accepts(String value) => all.contains(value);
}
