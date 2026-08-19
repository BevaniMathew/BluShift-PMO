import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/commercials/margin.dart';
import 'package:project_planner/features/people/people_repository.dart';

/// Org-level people management. Admins can edit roles and cost/sale rates; PMs
/// can edit the cost/sale rates that drive their project margins, but not roles.
class PeopleView extends StatefulWidget {
  const PeopleView({
    super.key,
    required this.peopleRepository,
    required this.canEdit,
    this.canEditRates = false,
  });

  final PeopleRepository peopleRepository;

  /// Full edit (roles included) — admins only.
  final bool canEdit;

  /// Edit the cost/sale rate cells only — PMs, so they can resolve the margin
  /// gap themselves instead of hitting a dead-end. Implied by [canEdit].
  final bool canEditRates;

  @override
  State<PeopleView> createState() => _PeopleViewState();
}

class _PeopleViewState extends State<PeopleView> {
  void _update(Person person) {
    widget.peopleRepository.update(person);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.peopleRepository.getPeople();
    final canEditRates = widget.canEdit || widget.canEditRates;
    return ListView(
      children: [
        Text('ORGANISATION', style: BluShift.sectionLabel),
        const SizedBox(height: 6),
        Text('People', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          widget.canEdit
              ? 'Manage roles and the cost / sale rates that drive project margin.'
              : canEditRates
              ? 'Edit the cost / sale rates that drive project margin. Roles are managed by an admin.'
              : 'Company members and their roles. Rates are managed by an admin.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              const _HeaderRow(),
              const Divider(height: 1),
              for (var i = 0; i < people.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _PersonRow(
                  person: people[i],
                  canEdit: widget.canEdit,
                  canEditRates: canEditRates,
                  onChanged: _update,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: BluShift.navy,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: const Row(
        children: [
          Expanded(flex: 4, child: Text('MEMBER', style: _th)),
          Expanded(flex: 3, child: Text('ROLE', style: _th)),
          Expanded(flex: 2, child: Text('COST / HR', style: _th)),
          Expanded(flex: 2, child: Text('SALE / HR', style: _th)),
        ],
      ),
    );
  }
}

const _th = TextStyle(
  color: BluShift.blueMuted,
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.1,
);

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.canEdit,
    required this.canEditRates,
    required this.onChanged,
  });

  final Person person;
  final bool canEdit;
  final bool canEditRates;
  final ValueChanged<Person> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: BluShift.lightBlue,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    person.name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      color: BluShift.blueDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        person.email.isEmpty ? person.jobTitle : person.email,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: BluShift.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: canEdit
                ? DropdownButton<PersonRole>(
                    value: person.role,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final role in PersonRole.values)
                        DropdownMenuItem(value: role, child: Text(role.label)),
                    ],
                    onChanged: (role) {
                      if (role != null) onChanged(person.copyWith(role: role));
                    },
                  )
                : _RolePill(role: person.role),
          ),
          Expanded(
            flex: 2,
            child: _RateCell(
              value: person.costRate,
              editable: canEditRates,
              fieldKey: 'cost-${person.id}',
              onSubmit: (v) => onChanged(person.copyWith(costRate: v)),
            ),
          ),
          Expanded(
            flex: 2,
            child: _RateCell(
              value: person.saleRate,
              editable: canEditRates,
              fieldKey: 'sale-${person.id}',
              onSubmit: (v) => onChanged(person.copyWith(saleRate: v)),
            ),
          ),
        ],
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.role});

  final PersonRole role;

  @override
  Widget build(BuildContext context) {
    final color = switch (role) {
      PersonRole.pm => BluShift.blue,
      PersonRole.admin => BluShift.purple,
      PersonRole.developer => BluShift.green,
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          role.label,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _RateCell extends StatelessWidget {
  const _RateCell({
    required this.value,
    required this.editable,
    required this.fieldKey,
    required this.onSubmit,
  });

  final double value;
  final bool editable;
  final String fieldKey;
  final ValueChanged<double> onSubmit;

  @override
  Widget build(BuildContext context) {
    if (!editable) {
      return Text(
        formatMoney(value),
        style: BluShift.mono.copyWith(fontSize: 13, color: BluShift.ink),
      );
    }
    return SizedBox(
      width: 110,
      child: TextFormField(
        key: ValueKey('$fieldKey-$value'),
        initialValue: value.round().toString(),
        keyboardType: TextInputType.number,
        style: BluShift.mono.copyWith(fontSize: 13, color: BluShift.ink),
        decoration: const InputDecoration(
          isDense: true,
          prefixText: 'R ',
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        onFieldSubmitted: (raw) {
          final parsed = double.tryParse(raw.replaceAll(RegExp(r'[,\s]'), ''));
          if (parsed != null) onSubmit(parsed);
        },
      ),
    );
  }
}
