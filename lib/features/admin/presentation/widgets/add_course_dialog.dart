import 'dart:typed_data';

import 'package:fiuuassistant/features/courses_screen/data/models/course_model.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

class AddCourseDialog extends StatefulWidget {
  final CourseModel? course; // Nullable para admitir creación de nuevos cursos
  const AddCourseDialog({super.key, this.course});

  @override
  State<AddCourseDialog> createState() => _AddCourseDialogState();
}

class _AddCourseDialogState extends State<AddCourseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _instructorController = TextEditingController();
  final _durationController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _imageBytes;
  String? _category;
  bool _isSaving = false;
  late String _courseId; // ID del curso (nuevo o existente)

  static const int _maxImageSize = 5 * 1024 * 1024; // 5MB

  @override
  void initState() {
    super.initState();
    // Si es edición, cargar datos del curso. Si es nuevo, generar ID.
    _courseId = widget.course?.id ?? const Uuid().v4();
    _titleController.text = widget.course?.title ?? '';
    _descriptionController.text = widget.course?.description ?? '';
    _instructorController.text = widget.course?.instructor ?? '';
    _durationController.text = widget.course?.duration ?? '';
    _category = widget.course?.category;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _instructorController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _saveCourse() async {
    if (!_formKey.currentState!.validate()) return;
    if (_category == null) {
      _showMessage('Seleccione una categoría');
      return;
    }

    setState(() => _isSaving = true);

    try {
      String imageUrl = widget.course?.imgUrl ?? '';
      
      // Subir imagen si se seleccionó una nueva
      if (_selectedImage != null && _imageBytes != null) {
        final extension = _getImageExtension(_selectedImage!);
        imageUrl = await _uploadImage(
          courseId: _courseId,
          imageBytes: _imageBytes!,
          extension: extension,
        );
      }

      if (!mounted) return;

      // Retornar datos del curso (nuevo o editado)
      Navigator.pop(context, {
        'id': _courseId,
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'imgUrl': imageUrl,
        'category': _category!,
        'instructor': _instructorController.text.trim(),
        'duration': _durationController.text.trim(),
        'rating': 0.0,
        'isNew': true,
        'module': <Map<String, dynamic>>[],
      });
    } on FirebaseException catch (e) {
      if (mounted) {
        _showMessage(_getFirebaseErrorMessage(e.code));
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Error al guardar el curso: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _getImageExtension(XFile image) {
    final extension = image.name.split('.').last.toLowerCase();
    const allowedExtensions = ['jpg', 'jpeg', 'png'];
    if (!allowedExtensions.contains(extension)) {
      throw Exception('Formato no permitido. Use JPG, JPEG o PNG.');
    }
    return extension;
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxHeight: 1600,
      );
      if (image == null) return;

      final bytes = await image.readAsBytes();
      if (bytes.length > _maxImageSize) {
        _showMessage('La imagen debe ser menor a 5MB.');
        return;
      }

      if (!mounted) return;
      setState(() {
        _selectedImage = image;
        _imageBytes = bytes;
      });
    } catch (e) {
      if (mounted) {
        _showMessage('Error al seleccionar la imagen.');
      }
    }
  }

  Future<String> _uploadImage({
    required String courseId,
    required Uint8List imageBytes,
    required String extension,
  }) async {
    final storageRef = FirebaseStorage.instance.ref().child(
          "courses/$courseId.$extension",
        );
    final metadata = SettableMetadata(
      contentType: extension == 'png' ? 'image/png' : 'image/jpeg',
    );
    await storageRef.putData(imageBytes, metadata);
    return await storageRef.getDownloadURL();
  }

  String _getFirebaseErrorMessage(String? code) {
    switch (code) {
      case 'unauthorized':
        return 'No tienes permisos para subir imágenes.';
      case 'canceled':
        return 'Subida cancelada.';
      case 'retry-limit-exceeded':
        return 'Límite de intentos superado.';
      default:
        return 'Error al subir la imagen.';
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.course == null ? 'Crear Nuevo Curso' : 'Editar Curso'),
      content: SizedBox(
        width: 900,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // --- Imagen del curso ---
                InkWell(
                  onTap: _isSaving ? null : _pickImage,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 180,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: _imageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              _imageBytes!,
                              fit: BoxFit.cover,
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 45,
                                color: Colors.indigo,
                              ),
                              const SizedBox(height: 8),
                              const Text('Seleccionar imagen'),
                              Text(
                                'Formatos: JPG, PNG (Máx. 5MB)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                if (_selectedImage != null)
                  TextButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => setState(() {
                              _selectedImage = null;
                              _imageBytes = null;
                            }),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Quitar imagen'),
                  ),
                const SizedBox(height: 20),

                // --- Título ---
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del curso',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value?.trim().isEmpty ?? true
                      ? 'Ingrese el nombre del curso'
                      : null,
                ),
                const SizedBox(height: 16),

                // --- Descripción ---
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 4,
                  maxLength: 500,
                  validator: (value) => value?.trim().isEmpty ?? true
                      ? 'Ingrese una descripción'
                      : null,
                ),
                const SizedBox(height: 16),

                // --- Instructor ---
                TextFormField(
                  controller: _instructorController,
                  decoration: const InputDecoration(
                    labelText: 'Instructor',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value?.trim().isEmpty ?? true
                      ? 'Ingrese el nombre del instructor'
                      : null,
                ),
                const SizedBox(height: 16),

                // --- Duración ---
                TextFormField(
                  controller: _durationController,
                  decoration: const InputDecoration(
                    labelText: 'Duración (ej: 4 semanas)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value?.trim().isEmpty ?? true
                      ? 'Ingrese la duración'
                      : null,
                ),
                const SizedBox(height: 16),

                // --- Categorías ---
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Categoría',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'PSI', child: Text('Psicología')),
                    DropdownMenuItem(value: 'IS', child: Text('Ingeniería')),
                    DropdownMenuItem(value: 'ADM', child: Text('Administración')),
                  ],
                  onChanged: _isSaving ? null : (value) => setState(() => _category = value),
                  validator: (value) => value == null ? 'Seleccione una categoría' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: _isSaving ? null : _saveCourse,
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save),
          label: Text(_isSaving ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
  }
}
