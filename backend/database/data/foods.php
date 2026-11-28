<?php

/*
 * The built-in food list: [name, emoji, category, serving, kcal, protein g,
 * carbs g, fat g], per serving.
 *
 * Values are approximate. Common foods follow typical nutrition-table
 * values; Ethiopian dishes vary a lot by recipe (how much niter kibbeh went
 * in), so they're middle-of-the-road estimates. The app always shows them
 * as estimates the user can adjust.
 */
return [
    // Ethiopian
    ['Injera', '🫓', 'ethiopian', '1 piece (150 g)', 180, 6, 37, 1],
    ['Shiro wat', '🥣', 'ethiopian', '1 cup (240 g)', 300, 14, 30, 14],
    ['Misir wat', '🍲', 'ethiopian', '1 cup (240 g)', 280, 14, 35, 9],
    ['Doro wat', '🍗', 'ethiopian', '1 serving with egg (250 g)', 400, 30, 12, 26],
    ['Tibs', '🥩', 'ethiopian', '1 plate (200 g)', 450, 40, 6, 30],
    ['Kitfo', '🥩', 'ethiopian', '1 serving (150 g)', 450, 30, 0, 36],
    ['Gomen', '🥬', 'ethiopian', '1 cup (150 g)', 120, 4, 10, 8],
    ['Firfir', '🍛', 'ethiopian', '1 plate (250 g)', 380, 10, 55, 13],
    ['Beyaynetu', '🍱', 'ethiopian', '1 plate with injera', 650, 25, 100, 18],
    ['Ful', '🫘', 'ethiopian', '1 bowl (250 g)', 350, 17, 40, 13],
    ['Chechebsa', '🥞', 'ethiopian', '1 plate (200 g)', 500, 9, 60, 25],
    ['Genfo', '🥣', 'ethiopian', '1 bowl (300 g)', 450, 10, 70, 15],
    ['Sambusa', '🥟', 'ethiopian', '1 piece (60 g)', 150, 4, 15, 8],
    ['Kolo', '🌾', 'ethiopian', '1 handful (30 g)', 115, 4, 22, 1.5],
    ['Dabo', '🍞', 'ethiopian', '1 slice (50 g)', 130, 4, 25, 1.5],
    ['Macchiato', '☕', 'drink', '1 cup with sugar', 60, 2, 8, 2],
    ['Buna', '☕', 'drink', '1 cup, black', 5, 0, 0, 0],

    // Protein
    ['Chicken breast', '🍗', 'protein', '150 g cooked', 248, 46, 0, 5.4],
    ['Egg', '🥚', 'protein', '1 large', 72, 6.3, 0.4, 4.8],
    ['Beef steak', '🥩', 'protein', '150 g cooked', 375, 39, 0, 24],
    ['Tilapia fillet', '🐟', 'protein', '150 g cooked', 190, 39, 0, 4],
    ['Canned tuna', '🐟', 'protein', '1 can (120 g, drained)', 130, 29, 0, 1],
    ['Greek yogurt', '🥛', 'protein', '1 pot (170 g)', 150, 20, 8, 4],
    ['Whey protein shake', '🥤', 'protein', '1 scoop (30 g) in water', 120, 24, 3, 1.5],
    ['Lentils', '🫘', 'protein', '1 cup cooked (200 g)', 230, 18, 40, 0.8],

    // Carbs
    ['White rice', '🍚', 'carbs', '1 cup cooked (160 g)', 205, 4.3, 45, 0.4],
    ['Pasta', '🍝', 'carbs', '1 cup cooked (140 g)', 220, 8, 43, 1.3],
    ['Oats', '🥣', 'carbs', '50 g dry', 190, 6.5, 34, 3.4],
    ['Potato', '🥔', 'carbs', '1 medium, baked', 160, 4.3, 37, 0.2],
    ['Whole-wheat bread', '🍞', 'carbs', '1 slice', 80, 4, 14, 1],

    // Fruit and veg
    ['Banana', '🍌', 'fruit', '1 medium', 105, 1.3, 27, 0.4],
    ['Apple', '🍎', 'fruit', '1 medium', 95, 0.5, 25, 0.3],
    ['Avocado', '🥑', 'fruit', '½ fruit (100 g)', 160, 2, 9, 15],
    ['Orange', '🍊', 'fruit', '1 medium', 62, 1.2, 15, 0.2],
    ['Mango', '🥭', 'fruit', '1 cup sliced', 100, 1.4, 25, 0.6],

    // Snacks
    ['Peanut butter', '🥜', 'snack', '2 tbsp (32 g)', 190, 7, 7, 16],
    ['Almonds', '🌰', 'snack', '1 handful (28 g)', 165, 6, 6, 14],
    ['Chocolate bar', '🍫', 'snack', '1 bar (45 g)', 235, 3, 26, 13],

    // Drinks
    ['Milk', '🥛', 'drink', '1 cup whole (240 ml)', 150, 8, 12, 8],
    ['Orange juice', '🧃', 'drink', '1 cup (240 ml)', 110, 2, 26, 0.5],
    ['Soda', '🥤', 'drink', '1 can (330 ml)', 140, 0, 35, 0],

    // Meals out
    ['Pizza', '🍕', 'meal', '1 slice', 285, 12, 36, 10],
    ['Burger', '🍔', 'meal', '1 burger', 500, 25, 40, 26],
    ['French fries', '🍟', 'meal', '1 medium portion', 365, 4, 48, 17],
    ['Spaghetti bolognese', '🍝', 'meal', '1 plate', 450, 22, 60, 14],
];
