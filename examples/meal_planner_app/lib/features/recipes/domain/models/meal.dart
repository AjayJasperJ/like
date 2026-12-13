import 'package:equatable/equatable.dart';

/// Ingredient + measurement pair parsed from TheMealDB dynamic fields.
class IngredientMeasure extends Equatable {
  final String ingredient;
  final String measure;

  const IngredientMeasure({
    required this.ingredient,
    required this.measure,
  });

  factory IngredientMeasure.fromJson(Map<String, dynamic> json) =>
      IngredientMeasure(
        ingredient: (json['ingredient'] ?? '').toString(),
        measure: (json['measure'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'ingredient': ingredient,
        'measure': measure,
      };

  @override
  List<Object?> get props => [ingredient, measure];
}

/// Lightweight meal summary returned by filter/search/recent lists.
class MealSummary extends Equatable {
  final String id;
  final String name;
  final String thumbnail;
  final String? category;
  final String? area;

  const MealSummary({
    required this.id,
    required this.name,
    required this.thumbnail,
    this.category,
    this.area,
  });

  factory MealSummary.fromJson(Map<String, dynamic> json) => MealSummary(
        id: (json['idMeal'] ?? json['id'] ?? '').toString(),
        name: (json['strMeal'] ?? json['name'] ?? '').toString(),
        thumbnail: (json['strMealThumb'] ?? json['thumbnail'] ?? '').toString(),
        category: json['strCategory']?.toString() ?? json['category']?.toString(),
        area: json['strArea']?.toString() ?? json['area']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'thumbnail': thumbnail,
        if (category != null) 'category': category,
        if (area != null) 'area': area,
      };

  @override
  List<Object?> get props => [id, name, thumbnail, category, area];
}

/// Full recipe details including dynamic ingredients, instructions, and links.
class Meal extends Equatable {
  final String id;
  final String name;
  final String category;
  final String area;
  final String instructions;
  final String thumbnail;
  final String? youtubeUrl;
  final String? sourceUrl;
  final List<String> tags;
  final List<IngredientMeasure> ingredients;

  const Meal({
    required this.id,
    required this.name,
    required this.category,
    required this.area,
    required this.instructions,
    required this.thumbnail,
    this.youtubeUrl,
    this.sourceUrl,
    this.tags = const [],
    this.ingredients = const [],
  });

  MealSummary toSummary() => MealSummary(
        id: id,
        name: name,
        thumbnail: thumbnail,
        category: category,
        area: area,
      );

  factory Meal.fromJson(Map<String, dynamic> json) {
    final parsedIngredients = <IngredientMeasure>[];
    if (json['ingredients'] is List) {
      for (final item in json['ingredients'] as List) {
        if (item is Map<String, dynamic>) {
          parsedIngredients.add(IngredientMeasure.fromJson(item));
        }
      }
    } else {
      for (var i = 1; i <= 20; i++) {
        final ing = (json['strIngredient$i'] ?? '').toString().trim();
        final meas = (json['strMeasure$i'] ?? '').toString().trim();
        if (ing.isNotEmpty) {
          parsedIngredients.add(
            IngredientMeasure(ingredient: ing, measure: meas),
          );
        }
      }
    }

    final rawTags = (json['strTags'] ?? '').toString().trim();
    final tags = json['tags'] is List
        ? (json['tags'] as List).map((e) => e.toString()).toList()
        : (rawTags.isEmpty
            ? <String>[]
            : rawTags
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList());

    final yt = (json['strYoutube'] ?? json['youtubeUrl'] ?? '').toString().trim();
    final src = (json['strSource'] ?? json['sourceUrl'] ?? '').toString().trim();

    return Meal(
      id: (json['idMeal'] ?? json['id'] ?? '').toString(),
      name: (json['strMeal'] ?? json['name'] ?? '').toString(),
      category: (json['strCategory'] ?? json['category'] ?? '').toString(),
      area: (json['strArea'] ?? json['area'] ?? '').toString(),
      instructions:
          (json['strInstructions'] ?? json['instructions'] ?? '').toString(),
      thumbnail: (json['strMealThumb'] ?? json['thumbnail'] ?? '').toString(),
      youtubeUrl: yt.isEmpty ? null : yt,
      sourceUrl: src.isEmpty ? null : src,
      tags: tags,
      ingredients: parsedIngredients,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'area': area,
        'instructions': instructions,
        'thumbnail': thumbnail,
        if (youtubeUrl != null) 'youtubeUrl': youtubeUrl,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        'tags': tags,
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
      };

  @override
  List<Object?> get props => [
        id,
        name,
        category,
        area,
        instructions,
        thumbnail,
        youtubeUrl,
        sourceUrl,
        tags,
        ingredients,
      ];
}

/// Meal category metadata from `categories.php`.
class MealCategory extends Equatable {
  final String id;
  final String name;
  final String thumbnail;
  final String description;

  const MealCategory({
    required this.id,
    required this.name,
    required this.thumbnail,
    required this.description,
  });

  factory MealCategory.fromJson(Map<String, dynamic> json) => MealCategory(
        id: (json['idCategory'] ?? '').toString(),
        name: (json['strCategory'] ?? '').toString(),
        thumbnail: (json['strCategoryThumb'] ?? '').toString(),
        description: (json['strCategoryDescription'] ?? '').toString(),
      );

  @override
  List<Object?> get props => [id, name, thumbnail, description];
}
