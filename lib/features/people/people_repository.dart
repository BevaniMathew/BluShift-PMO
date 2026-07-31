enum PersonRole { pm, admin, developer }

extension PersonRoleX on PersonRole {
  String get label => switch (this) {
    PersonRole.pm => 'Project manager',
    PersonRole.admin => 'Admin',
    PersonRole.developer => 'Developer',
  };
}

/// A person who can be assigned to projects. Carries an access role and the
/// hourly cost/sale rates that drive project cost and margin (ZAR/hour).
class Person {
  const Person({
    required this.id,
    required this.name,
    this.role = PersonRole.developer,
    this.email = '',
    this.jobTitle = '',
    this.dailyCapacityHours = 8,
    this.costRate = 0,
    this.saleRate = 0,
  });

  final String id;
  final String name;
  final PersonRole role;
  final String email;
  final String jobTitle;
  final double dailyCapacityHours;
  final double costRate;
  final double saleRate;

  bool get isPm => role == PersonRole.pm;
  bool get isAdmin => role == PersonRole.admin;

  /// PMs and admins both use the manager shell (portfolio / dashboard).
  bool get isManager => role == PersonRole.pm || role == PersonRole.admin;

  Person copyWith({
    PersonRole? role,
    double? costRate,
    double? saleRate,
  }) => Person(
    id: id,
    name: name,
    role: role ?? this.role,
    email: email,
    jobTitle: jobTitle,
    dailyCapacityHours: dailyCapacityHours,
    costRate: costRate ?? this.costRate,
    saleRate: saleRate ?? this.saleRate,
  );
}

/// Simple in-memory registry of people. Names are the natural key.
class PeopleRepository {
  PeopleRepository([List<Person>? seed]) : _people = seed ?? <Person>[];

  factory PeopleRepository.seeded() => PeopleRepository([
    const Person(
      id: 'p-bevani',
      name: 'Bevani',
      role: PersonRole.pm,
      email: 'bevani.mathew@blu-shift.co.za',
      jobTitle: 'Project lead',
      costRate: 650,
      saleRate: 1400,
    ),
    const Person(
      id: 'p-thandi',
      name: 'Thandi',
      role: PersonRole.admin,
      email: 'thandi@blu-shift.co.za',
      jobTitle: 'Operations',
      costRate: 700,
      saleRate: 1500,
    ),
    const Person(
      id: 'p-ezile',
      name: 'Ezile',
      role: PersonRole.developer,
      email: 'ezile@blu-shift.co.za',
      jobTitle: 'Developer',
      costRate: 450,
      saleRate: 1100,
    ),
    const Person(
      id: 'p-daniel',
      name: 'Daniel',
      role: PersonRole.developer,
      email: 'daniel@blu-shift.co.za',
      jobTitle: 'Developer',
      costRate: 450,
      saleRate: 1100,
    ),
    const Person(
      id: 'p-sheldon',
      name: 'Sheldon',
      role: PersonRole.developer,
      email: 'sheldon@blu-shift.co.za',
      jobTitle: 'Analyst',
      costRate: 400,
      saleRate: 1000,
    ),
  ]);

  final List<Person> _people;

  List<Person> getPeople() => List.unmodifiable(_people);

  Person? byName(String name) {
    final matches = _people
        .where((p) => p.name.toLowerCase() == name.toLowerCase())
        .toList();
    return matches.isEmpty ? null : matches.first;
  }

  Person? byId(String id) {
    final matches = _people.where((p) => p.id == id).toList();
    return matches.isEmpty ? null : matches.first;
  }

  /// Resolve the person an allocation refers to: by stable [id] first, falling
  /// back to [name] for legacy allocations captured before ids were stored.
  /// This is the single link that drives cost, margin and capacity, so it must
  /// not silently miss.
  Person? byIdOrName(String? id, String name) {
    if (id != null) {
      final match = byId(id);
      if (match != null) return match;
    }
    return byName(name);
  }

  Person addPerson({required String name, String role = ''}) {
    final trimmed = name.trim();
    final existing = byName(trimmed);
    if (existing != null) return existing;
    final person = Person(
      id: 'p-${_people.length + 1}-${trimmed.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}',
      name: trimmed,
      jobTitle: role.trim(),
    );
    _people.add(person);
    return person;
  }

  Person update(Person person) {
    final index = _people.indexWhere((p) => p.id == person.id);
    if (index == -1) {
      _people.add(person);
    } else {
      _people[index] = person;
    }
    return person;
  }
}
