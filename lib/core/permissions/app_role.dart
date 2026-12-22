/// Roles supported by Manikutti.
///
/// Release v1 runs strictly in personal mode ([owner] active only).
/// [familyMember] and [viewer] are kept ready for future v2+ releases so no
/// rewrite is required when family sharing is introduced.
enum AppRole {
  owner(
    id: 'owner',
    label: 'Owner (Personal)',
    description:
        'Full access to personal income, expenses, fixed bills, and 2027 diary.',
  ),
  familyMember(
    id: 'family_member',
    label: 'Family Member',
    description: 'Reserved for v2+ shared family ledger.',
  ),
  viewer(
    id: 'viewer',
    label: 'Viewer',
    description: 'Read-only access to dashboard and logs.',
  );

  const AppRole({
    required this.id,
    required this.label,
    required this.description,
  });

  final String id;
  final String label;
  final String description;

  static AppRole fromId(String? id) {
    return AppRole.values.firstWhere(
      (role) => role.id == id,
      orElse: () => AppRole.owner,
    );
  }
}
