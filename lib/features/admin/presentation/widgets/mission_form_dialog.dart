import 'package:fiuuassistant/features/regulation_missions/domain/entities/regulation_mission.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MissionFormDialog extends StatefulWidget {
  final RegulationMission? mission;

  const MissionFormDialog({super.key, this.mission});
  State<MissionFormDialog> createState() => _MissionFormDialogState();
}

class _MissionFormDialogState extends State<MissionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final String _missionId;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _xpRewardController;
  late final TextEditingController _scientificBenefitController;
  late final TextEditingController _actionTipController;

  late MissionCategory _selectedCategory;
  late String _selectedIconName;
  bool _isSaving = false;

  final List<Map<String, dynamic>> _iconCatalog = const [
    {
      'name': 'coffe',
      'label': 'Café / Desayuno',
      'icon': Icons.coffee_outlined,
    },
    {
      'name': 'fitness_center',
      'label': 'Ejercicio / Física',
      'icon': Icons.fitness_center,
    },
    {
      'name': 'volunteer_activism',
      'label': 'Social / Corazón',
      'icon': Icons.volunteer_activism_outlined,
    },
    {'name': 'air', 'label': 'Respiración / Vagal', 'icon': Icons.air_outlined},
    {
      'name': 'visibility',
      'label': 'Atención / Ojo',
      'icon': Icons.visibility_outlined,
    },
    {
      'name': 'accessibility_new',
      'label': 'Postura / Cuerpo',
      'icon': Icons.accessibility_new,
    },
    {
      'name': 'self_improvement',
      'label': 'Meditación / Mente',
      'icon': Icons.self_improvement,
    },
    {'name': 'spa', 'label': 'Calma / Spa', 'icon': Icons.spa_outlined},
    {
      'name': 'nature_people',
      'label': 'Naturaleza',
      'icon': Icons.nature_people_outlined,
    },
    {
      'name': 'Psychology',
      'label': 'Cerebro / Cognición',
      'icon': Icons.psychology_outlined,
    },
  ];
  @override
  void initState() {
    super.initState();
    final m = widget.mission;
    _missionId = m?.id ?? 'm_${Uuid().v4().substring(0, 8)}';
    _titleController = TextEditingController(text: m?.title);
    _descriptionController = TextEditingController(text: m?.description);
    _xpRewardController = TextEditingController(
      text: m != null ? m.xpReward.toString() : '30',
    );
    _scientificBenefitController = TextEditingController(
      text: m?.scientificBenefit,
    );
    _actionTipController = TextEditingController(text: m?.actionTip ?? '');

    _selectedCategory = m?.category ?? MissionCategory.mindfulness;
    _selectedIconName = m?.iconName ?? 'self_improvement';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _xpRewardController.dispose();
    _scientificBenefitController.dispose();
    _actionTipController.dispose();
    super.dispose();
  }

  Color _getCategoryColor(MissionCategory category) {
    switch (category) {
      case MissionCategory.matutino:
        return const Color(0xFFFF9800);
      case MissionCategory.estudio:
        return const Color(0xFF2196F3);
      case MissionCategory.social:
        return const Color(0xFFE91E63);
      case MissionCategory.emocional:
        return const Color(0xFF9C27B0);
      case MissionCategory.fisica:
        return const Color(0xFF4CAF50);
      case MissionCategory.mindfulness:
        return const Color(0xFF00BCD4);
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final mission = RegulationMission(
        id: _missionId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        xpReward: int.tryParse(_xpRewardController.text.trim()) ?? 30,
        scientificBenefit: _scientificBenefitController.text.trim(),
        iconName: _selectedIconName,
        actionTip: _actionTipController.text.trim(),
      );

      // Guardado en Firestore en la colección global
      await FirebaseFirestore.instance
          .collection('regulation_missions')
          .doc(_missionId)
          .set(mission.toJson(), SetOptions(merge: true));

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.mission == null
                  ? '¡Misión "${mission.title}" creada con éxito!'
                  : '¡Misión "${mission.title}" actualizada con éxito!',
            ),
            backgroundColor: const Color(0xFF1A237E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar la misión: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.mission != null;
    final categoryColor = _getCategoryColor(_selectedCategory);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 850),
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Encabezado del diálogo
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(
                          0xFF1A237E,
                        ).withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.self_improvement,
                          color: Color(0xFF1A237E),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        isEditing
                            ? "Editar Misión de Regulación"
                            : "Crear Nueva Misión",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A237E),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: "Cerrar",
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isEditing
                    ? "Modifica los datos de la misión en el catálogo dinámico."
                    : "Completa los campos para añadir una nueva misión al catálogo disponible para los usuarios.",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const Divider(height: 28),

              // Cuerpo con formulario desplazable
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    children: [
                      // Fila 1: Título de la misión
                      TextFormField(
                        controller: _titleController,
                        enabled: !_isSaving,
                        maxLength: 120,
                        decoration: const InputDecoration(
                          labelText: "Título de la Misión *",
                          hintText: "Ej. Misión Matutina: Grounding Táctil",
                          prefixIcon: Icon(Icons.title),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'El título es obligatorio.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Fila 2: Categoría y Recompensa de XP
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Selector de Categoría
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<MissionCategory>(
                              value: _selectedCategory,
                              decoration: const InputDecoration(
                                labelText: "Categoría *",
                                prefixIcon: Icon(Icons.category_outlined),
                                border: OutlineInputBorder(),
                              ),
                              items: MissionCategory.values.map((category) {
                                final color = _getCategoryColor(category);
                                return DropdownMenuItem(
                                  value: category,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        category.name.toUpperCase(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: color,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: _isSaving
                                  ? null
                                  : (cat) {
                                      if (cat != null) {
                                        setState(() => _selectedCategory = cat);
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Recompensa de XP
                          Expanded(
                            flex: 1,
                            child: TextFormField(
                              controller: _xpRewardController,
                              enabled: !_isSaving,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: "Recompensa XP *",
                                hintText: "30",
                                prefixIcon: Icon(
                                  Icons.stars_rounded,
                                  color: Colors.amber,
                                ),
                                suffixText: "XP",
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Ingresa XP';
                                }
                                final parsed = int.tryParse(value.trim());
                                if (parsed == null ||
                                    parsed <= 0 ||
                                    parsed > 500) {
                                  return 'Entre 1 y 500';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Fila 3: Selector visual interactivo de Icono
                      const Text(
                        "Selecciona el Icono Representativo *",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: _iconCatalog.map((item) {
                            final isSelected =
                                _selectedIconName == item['name'];
                            return InkWell(
                              onTap: _isSaving
                                  ? null
                                  : () => setState(
                                      () => _selectedIconName =
                                          item['name'] as String,
                                    ),
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? categoryColor.withValues(alpha: 0.15)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? categoryColor
                                        : Colors.grey.shade300,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      item['icon'] as IconData,
                                      size: 20,
                                      color: isSelected
                                          ? categoryColor
                                          : Colors.grey.shade700,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      item['label'] as String,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isSelected
                                            ? categoryColor
                                            : Colors.grey.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Fila 4: Beneficio Científico
                      TextFormField(
                        controller: _scientificBenefitController,
                        enabled: !_isSaving,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: "Beneficio Científico *",
                          hintText:
                              "Ej. Grounding táctil y reducción del cortisol",
                          prefixIcon: Icon(Icons.science_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'El beneficio científico es obligatorio.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Fila 5: Consejo / Tip Práctico
                      TextFormField(
                        controller: _actionTipController,
                        enabled: !_isSaving,
                        maxLines: 2,
                        maxLength: 400,
                        decoration: const InputDecoration(
                          labelText: "Consejo o Tip Práctico (Opcional)",
                          hintText:
                              "Ej. Siente la calidez de la taza o la textura de tu ropa.",
                          prefixIcon: Icon(Icons.lightbulb_outline),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Fila 6: Descripción Detallada
                      TextFormField(
                        controller: _descriptionController,
                        enabled: !_isSaving,
                        maxLines: 4,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          labelText: "Descripción detallada del ejercicio *",
                          hintText:
                              "Explica paso a paso qué debe realizar el usuario...",
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'La descripción es obligatoria.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(height: 24),

              // Botones de Acción (Cancelar / Guardar)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text("Cancelar"),
                  ),
                  const SizedBox(width: 14),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _handleSave,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            isEditing ? Icons.save_outlined : Icons.add_task,
                          ),
                    label: Text(isEditing ? "Guardar Cambios" : "Crear Misión"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A237E),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
