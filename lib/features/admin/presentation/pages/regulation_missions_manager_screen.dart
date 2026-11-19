import 'package:fiuuassistant/features/admin/presentation/widgets/mission_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fiuuassistant/features/regulation_missions/domain/entities/regulation_mission.dart';
import 'package:fiuuassistant/features/regulation_missions/data/datasources/regulation_missions_bank.dart';

class RegulationMissionsManagerScreen extends StatefulWidget {
  const RegulationMissionsManagerScreen({super.key});

  @override
  State<StatefulWidget> createState() => RegulationMissionManagerScreenState();
}

class RegulationMissionManagerScreenState
    extends State<RegulationMissionsManagerScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  MissionCategory? _filterCategory;
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  IconData _resolveIcon(String iconName) {
    switch (iconName) {
      case 'coffe':
        return Icons.coffee_outlined;
      case 'fitness_center':
        return Icons.fitness_center;
      case 'volunteer_activism':
        return Icons.volunteer_activism;
      case 'air':
        return Icons.air_outlined;
      case 'visibility':
        return Icons.vibration_outlined;
      case 'accessibility_new':
        return Icons.accessibility_new;
      default:
        return Icons.self_improvement;
    }
  }

  Color _resolveCategoryColor(MissionCategory category) {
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

  Future<void> _seedDefaultMissions() async {
    final batch = FirebaseFirestore.instance.batch();
    for (final mission in RegulationMissionsBank.allMission) {
      final docRef = FirebaseFirestore.instance
          .collection('regulation_missions')
          .doc(mission.id);
      batch.set(docRef, mission.toJson());
    }
    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catálogo inicial exitosamente en Firebase'),
          backgroundColor: Color(0xFF1A237E),
        ),
      );
    }
  }

  Future<void> _deleteMission(String missionId, String title) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Missión'),
        content: Text('¿Seguro que deseas eliminar la missión "$title"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection("regulation_missions")
          .doc(missionId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mission Eliminada del catalogo')),
        );
      }
    }
  }

  void _openEditDialog(RegulationMission mission) {
    showDialog(
      context: context,
      builder: (_) => MissionFormDialog(mission: mission),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 380,
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: "Buscar por titulo o benefició...",
                    prefix: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.search),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = "");
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              DropdownButton<MissionCategory?>(
                value: _filterCategory,
                hint: const Text('Todas las categorias'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Todas las Categorias'),
                  ),
                  ...MissionCategory.values.map(
                    (cat) => DropdownMenuItem(
                      value: cat,
                      child: Text(cat.name.toUpperCase()),
                    ),
                  ),
                ],
                onChanged: (cat) => setState(() => _filterCategory = cat),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('regulation_missions')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error al cargar: ${snapshot.error}'),
                  );
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.task_alt,
                          size: 64,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          "No hay missiones registradas en la categoria.",
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        const SizedBox(height: 6),
                        ElevatedButton.icon(
                          onPressed: _seedDefaultMissions,
                          label: const Text(
                            "Cargar Catálogo Inicial por defecto",
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1A237E),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final missions = docs
                    .map((d) => RegulationMission.fromJson(d.data()))
                    .where((m) {
                      final matchesSearch =
                          m.title.toLowerCase().contains(_searchQuery) ||
                          m.scientificBenefit.toLowerCase().contains(
                            _searchQuery,
                          );
                      final matchesCat =
                          _filterCategory == null ||
                          m.category == _filterCategory;
                      return matchesSearch && matchesCat;
                    })
                    .toList();
                if (missions.isEmpty) {
                  return const Center(
                    child: Text("Nose encontro missiones con esos filtros."),
                  );
                }
                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 450,
                    mainAxisExtent: 250,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: missions.length,
                  itemBuilder: (context, index) {
                    final mission = missions[index];
                    final catColor = _resolveCategoryColor(mission.category);
                    return Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: catColor.withValues(
                                    alpha: 0.15,
                                  ),
                                  child: Icon(
                                    _resolveIcon(mission.iconName),
                                    color: catColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: catColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    mission.category.name.toUpperCase(),
                                    style: TextStyle(
                                      color: catColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Chip(
                                  label: Text("+${mission.xpReward} XP"),
                                  backgroundColor: Colors.amber.shade100,
                                  labelStyle: TextStyle(
                                    color: Colors.amber.shade900,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              mission.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "💡 ${mission.scientificBenefit}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Expanded(
                              child: Text(
                                mission.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  onPressed: () =>
                                      _deleteMission(mission.id, mission.title),
                                  icon: Icon(
                                    Icons.delete,
                                    color: Colors.redAccent,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _openEditDialog(mission),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: Colors.orange,
                                    size: 20,
                                  ),
                                  tooltip: "Eliminar",
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
