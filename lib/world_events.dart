class WorldEvent {
  final int month, day;
  final String emoji, name;
  const WorldEvent(this.month, this.day, this.emoji, this.name);
}

const List<WorldEvent> kWorldEvents = [
  // January
  WorldEvent(1, 1, '🎆', "New Year's Day"),
  WorldEvent(1, 4, '📖', 'World Braille Day'),
  WorldEvent(1, 24, '🎓', 'International Day of Education'),
  WorldEvent(1, 27, '🕯️', 'International Holocaust Remembrance Day'),
  WorldEvent(1, 28, '🔒', 'Data Privacy Day'),
  // February
  WorldEvent(2, 4, '🎗️', 'World Cancer Day'),
  WorldEvent(2, 11, '🔬', 'International Day of Women and Girls in Science'),
  WorldEvent(2, 13, '📻', 'World Radio Day'),
  WorldEvent(2, 14, '❤️', "Valentine's Day"),
  WorldEvent(2, 20, '⚖️', 'World Day of Social Justice'),
  WorldEvent(2, 21, '🗣️', 'International Mother Language Day'),
  WorldEvent(2, 29, '🐸', 'Leap Day'),
  // March
  WorldEvent(3, 1, '🤝', 'Zero Discrimination Day'),
  WorldEvent(3, 3, '🐼', 'World Wildlife Day'),
  WorldEvent(3, 8, '👩', "International Women's Day"),
  WorldEvent(3, 14, '🥧', 'Pi Day'),
  WorldEvent(3, 20, '😊', 'International Day of Happiness'),
  WorldEvent(3, 21, '🌳', 'International Day of Forests'),
  WorldEvent(3, 21, '📝', 'World Poetry Day'),
  WorldEvent(3, 21, '💛', 'World Down Syndrome Day'),
  WorldEvent(3, 22, '💧', 'World Water Day'),
  WorldEvent(3, 23, '🌦️', 'World Meteorological Day'),
  WorldEvent(3, 27, '🎭', 'World Theatre Day'),
  // April
  WorldEvent(4, 1, '🤡', "April Fools' Day"),
  WorldEvent(4, 2, '💙', 'World Autism Awareness Day'),
  WorldEvent(4, 6, '🏅', 'International Day of Sport for Development and Peace'),
  WorldEvent(4, 7, '🩺', 'World Health Day'),
  WorldEvent(4, 12, '🚀', 'International Day of Human Space Flight'),
  WorldEvent(4, 22, '🌍', 'Earth Day'),
  WorldEvent(4, 23, '📚', 'World Book Day'),
  WorldEvent(4, 29, '💃', 'International Dance Day'),
  WorldEvent(4, 30, '🎷', 'International Jazz Day'),
  // May
  WorldEvent(5, 1, '🛠️', "International Workers' Day"),
  WorldEvent(5, 3, '📰', 'World Press Freedom Day'),
  WorldEvent(5, 4, '⚔️', 'Star Wars Day'),
  WorldEvent(5, 8, '➕', 'World Red Cross Day'),
  WorldEvent(5, 12, '🩹', 'International Nurses Day'),
  WorldEvent(5, 15, '👨‍👩‍👧', 'International Day of Families'),
  WorldEvent(5, 18, '🖼️', 'International Museum Day'),
  WorldEvent(5, 20, '🐝', 'World Bee Day'),
  WorldEvent(5, 21, '🌐', 'World Day for Cultural Diversity'),
  WorldEvent(5, 22, '🦋', 'International Day for Biological Diversity'),
  WorldEvent(5, 23, '🐢', 'World Turtle Day'),
  WorldEvent(5, 25, '🧣', 'Towel Day'),
  WorldEvent(5, 28, '🩸', 'World Menstrual Hygiene Day'),
  WorldEvent(5, 31, '🚭', 'World No Tobacco Day'),
  // June
  WorldEvent(6, 1, '🥛', 'World Milk Day'),
  WorldEvent(6, 3, '🚲', 'World Bicycle Day'),
  WorldEvent(6, 5, '🌱', 'World Environment Day'),
  WorldEvent(6, 7, '🍎', 'World Food Safety Day'),
  WorldEvent(6, 8, '🌊', 'World Oceans Day'),
  WorldEvent(6, 14, '🩸', 'World Blood Donor Day'),
  WorldEvent(6, 20, '🏕️', 'World Refugee Day'),
  WorldEvent(6, 21, '🧘', 'International Day of Yoga'),
  WorldEvent(6, 21, '🎶', 'World Music Day'),
  WorldEvent(6, 30, '📱', 'Social Media Day'),
  // July
  WorldEvent(7, 11, '👥', 'World Population Day'),
  WorldEvent(7, 15, '🛠️', 'World Youth Skills Day'),
  WorldEvent(7, 17, '😀', 'World Emoji Day'),
  WorldEvent(7, 18, '✊', 'Nelson Mandela International Day'),
  WorldEvent(7, 20, '♟️', 'International Chess Day'),
  WorldEvent(7, 28, '🌿', 'World Nature Conservation Day'),
  WorldEvent(7, 29, '🐅', 'International Tiger Day'),
  WorldEvent(7, 30, '🤝', 'International Day of Friendship'),
  // August
  WorldEvent(8, 9, '🪶', 'International Day of the Worlds Indigenous Peoples'),
  WorldEvent(8, 10, '🦁', 'World Lion Day'),
  WorldEvent(8, 12, '🧑', 'International Youth Day'),
  WorldEvent(8, 12, '🐘', 'World Elephant Day'),
  WorldEvent(8, 19, '📷', 'World Photography Day'),
  WorldEvent(8, 19, '🧡', 'World Humanitarian Day'),
  // September
  WorldEvent(9, 5, '💝', 'International Day of Charity'),
  WorldEvent(9, 8, '📖', 'International Literacy Day'),
  WorldEvent(9, 10, '💚', 'World Suicide Prevention Day'),
  WorldEvent(9, 15, '🗳️', 'International Day of Democracy'),
  WorldEvent(9, 21, '🕊️', 'International Day of Peace'),
  WorldEvent(9, 21, '🧠', "World Alzheimer's Day"),
  WorldEvent(9, 27, '🧳', 'World Tourism Day'),
  WorldEvent(9, 29, '❤️', 'World Heart Day'),
  WorldEvent(9, 30, '🌐', 'International Translation Day'),
  // October
  WorldEvent(10, 1, '☕', 'International Coffee Day'),
  WorldEvent(10, 1, '👵', 'International Day of Older Persons'),
  WorldEvent(10, 2, '☮️', 'International Day of Non-Violence'),
  WorldEvent(10, 4, '🐾', 'World Animal Day'),
  WorldEvent(10, 5, '🍎', "World Teachers' Day"),
  WorldEvent(10, 9, '✉️', 'World Post Day'),
  WorldEvent(10, 10, '💚', 'World Mental Health Day'),
  WorldEvent(10, 11, '👧', 'International Day of the Girl Child'),
  WorldEvent(10, 16, '🌾', 'World Food Day'),
  WorldEvent(10, 24, '🇺🇳', 'United Nations Day'),
  WorldEvent(10, 31, '🎃', 'Halloween'),
  // November
  WorldEvent(11, 10, '🔭', 'World Science Day for Peace and Development'),
  WorldEvent(11, 13, '🤗', 'World Kindness Day'),
  WorldEvent(11, 14, '🩺', 'World Diabetes Day'),
  WorldEvent(11, 16, '🤝', 'International Day for Tolerance'),
  WorldEvent(11, 19, '👨', "International Men's Day"),
  WorldEvent(11, 19, '🚽', 'World Toilet Day'),
  WorldEvent(11, 20, '🧒', "Universal Children's Day"),
  WorldEvent(11, 21, '👋', 'World Hello Day'),
  WorldEvent(11, 21, '📺', 'World Television Day'),
  WorldEvent(11, 25, '🧡', 'International Day for the Elimination of Violence against Women'),
  // December
  WorldEvent(12, 1, '🎗️', 'World AIDS Day'),
  WorldEvent(12, 3, '♿', 'International Day of Persons with Disabilities'),
  WorldEvent(12, 5, '🙌', 'International Volunteer Day'),
  WorldEvent(12, 10, '🕊️', 'Human Rights Day'),
  WorldEvent(12, 11, '⛰️', 'International Mountain Day'),
  WorldEvent(12, 18, '🧳', 'International Migrants Day'),
  WorldEvent(12, 20, '🤲', 'International Human Solidarity Day'),
  WorldEvent(12, 24, '🎄', 'Christmas Eve'),
  WorldEvent(12, 25, '🎅', 'Christmas Day'),
  WorldEvent(12, 31, '🥂', "New Year's Eve"),
];

/// The world events of one day.
List<WorldEvent> worldEventsOn(int month, int day) => [
      for (final e in kWorldEvents)
        if (e.month == month && e.day == day) e,
    ];

/// The world events of one month (for the calendar list).
List<WorldEvent> worldEventsInMonth(int month) => [
      for (final e in kWorldEvents)
        if (e.month == month) e,
    ];
