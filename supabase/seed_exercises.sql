-- ExTrain – system exercise seed (idempotent)
-- Inserts ~120 built-in exercises. Re-running won't create duplicates.

insert into exercises (name, muscle_group, equipment, is_system)
select v.name, v.mg::muscle_group, v.eq, true
from (values
    -- Chest
    ('Barbell Bench Press', 'chest', 'Barbell'),
    ('Incline Barbell Bench Press', 'chest', 'Barbell'),
    ('Decline Barbell Bench Press', 'chest', 'Barbell'),
    ('Dumbbell Bench Press', 'chest', 'Dumbbell'),
    ('Incline Dumbbell Press', 'chest', 'Dumbbell'),
    ('Decline Dumbbell Press', 'chest', 'Dumbbell'),
    ('Dumbbell Fly', 'chest', 'Dumbbell'),
    ('Cable Fly', 'chest', 'Cable'),
    ('Cable Crossover', 'chest', 'Cable'),
    ('Machine Chest Press', 'chest', 'Machine'),
    ('Pec Deck', 'chest', 'Machine'),
    ('Push-Up', 'chest', 'Bodyweight'),
    ('Incline Push-Up', 'chest', 'Bodyweight'),
    ('Chest Dip', 'chest', 'Bodyweight'),

    -- Back
    ('Barbell Row', 'back', 'Barbell'),
    ('Pendlay Row', 'back', 'Barbell'),
    ('Dumbbell Row', 'back', 'Dumbbell'),
    ('T-Bar Row', 'back', 'Barbell'),
    ('Seated Cable Row', 'back', 'Cable'),
    ('Lat Pulldown', 'back', 'Cable'),
    ('Wide-Grip Lat Pulldown', 'back', 'Cable'),
    ('Close-Grip Lat Pulldown', 'back', 'Cable'),
    ('Pull-Up', 'back', 'Bodyweight'),
    ('Chin-Up', 'back', 'Bodyweight'),
    ('Assisted Pull-Up', 'back', 'Machine'),
    ('Machine Row', 'back', 'Machine'),
    ('Straight-Arm Pulldown', 'back', 'Cable'),
    ('Inverted Row', 'back', 'Bodyweight'),
    ('Rack Pull', 'back', 'Barbell'),
    ('Good Morning', 'back', 'Barbell'),

    -- Shoulders
    ('Overhead Press', 'shoulders', 'Barbell'),
    ('Seated Dumbbell Press', 'shoulders', 'Dumbbell'),
    ('Arnold Press', 'shoulders', 'Dumbbell'),
    ('Lateral Raise', 'shoulders', 'Dumbbell'),
    ('Cable Lateral Raise', 'shoulders', 'Cable'),
    ('Front Raise', 'shoulders', 'Dumbbell'),
    ('Rear Delt Fly', 'shoulders', 'Dumbbell'),
    ('Reverse Pec Deck', 'shoulders', 'Machine'),
    ('Face Pull', 'shoulders', 'Cable'),
    ('Upright Row', 'shoulders', 'Barbell'),
    ('Barbell Shrug', 'shoulders', 'Barbell'),
    ('Dumbbell Shrug', 'shoulders', 'Dumbbell'),
    ('Machine Shoulder Press', 'shoulders', 'Machine'),
    ('Landmine Press', 'shoulders', 'Barbell'),

    -- Legs
    ('Back Squat', 'legs', 'Barbell'),
    ('Front Squat', 'legs', 'Barbell'),
    ('Hack Squat', 'legs', 'Machine'),
    ('Leg Press', 'legs', 'Machine'),
    ('Romanian Deadlift', 'legs', 'Barbell'),
    ('Stiff-Leg Deadlift', 'legs', 'Barbell'),
    ('Bulgarian Split Squat', 'legs', 'Dumbbell'),
    ('Walking Lunge', 'legs', 'Dumbbell'),
    ('Goblet Squat', 'legs', 'Dumbbell'),
    ('Leg Extension', 'legs', 'Machine'),
    ('Lying Leg Curl', 'legs', 'Machine'),
    ('Seated Leg Curl', 'legs', 'Machine'),
    ('Standing Calf Raise', 'legs', 'Machine'),
    ('Seated Calf Raise', 'legs', 'Machine'),
    ('Box Squat', 'legs', 'Barbell'),
    ('Sumo Deadlift', 'legs', 'Barbell'),
    ('Step-Up', 'legs', 'Dumbbell'),
    ('Pistol Squat', 'legs', 'Bodyweight'),

    -- Biceps
    ('Barbell Curl', 'biceps', 'Barbell'),
    ('EZ-Bar Curl', 'biceps', 'Barbell'),
    ('Dumbbell Curl', 'biceps', 'Dumbbell'),
    ('Hammer Curl', 'biceps', 'Dumbbell'),
    ('Incline Dumbbell Curl', 'biceps', 'Dumbbell'),
    ('Preacher Curl', 'biceps', 'Barbell'),
    ('Concentration Curl', 'biceps', 'Dumbbell'),
    ('Cable Curl', 'biceps', 'Cable'),
    ('Spider Curl', 'biceps', 'Dumbbell'),
    ('Reverse Curl', 'biceps', 'Barbell'),

    -- Triceps
    ('Triceps Pushdown', 'triceps', 'Cable'),
    ('Rope Pushdown', 'triceps', 'Cable'),
    ('Overhead Triceps Extension', 'triceps', 'Dumbbell'),
    ('Skull Crusher', 'triceps', 'Barbell'),
    ('Close-Grip Bench Press', 'triceps', 'Barbell'),
    ('Triceps Dip', 'triceps', 'Bodyweight'),
    ('Bench Dip', 'triceps', 'Bodyweight'),
    ('Cable Overhead Extension', 'triceps', 'Cable'),
    ('Dumbbell Kickback', 'triceps', 'Dumbbell'),
    ('Diamond Push-Up', 'triceps', 'Bodyweight'),

    -- Core
    ('Plank', 'core', 'Bodyweight'),
    ('Side Plank', 'core', 'Bodyweight'),
    ('Crunch', 'core', 'Bodyweight'),
    ('Bicycle Crunch', 'core', 'Bodyweight'),
    ('Hanging Leg Raise', 'core', 'Bodyweight'),
    ('Lying Leg Raise', 'core', 'Bodyweight'),
    ('Russian Twist', 'core', 'Bodyweight'),
    ('Cable Crunch', 'core', 'Cable'),
    ('Ab Wheel Rollout', 'core', 'Other'),
    ('Mountain Climber', 'core', 'Bodyweight'),
    ('Sit-Up', 'core', 'Bodyweight'),
    ('Dead Bug', 'core', 'Bodyweight'),

    -- Glutes
    ('Hip Thrust', 'glutes', 'Barbell'),
    ('Barbell Glute Bridge', 'glutes', 'Barbell'),
    ('Cable Kickback', 'glutes', 'Cable'),
    ('Glute Kickback Machine', 'glutes', 'Machine'),
    ('Sumo Squat', 'glutes', 'Dumbbell'),
    ('Cable Pull-Through', 'glutes', 'Cable'),
    ('Frog Pump', 'glutes', 'Bodyweight'),
    ('Curtsy Lunge', 'glutes', 'Dumbbell'),

    -- Full body
    ('Deadlift', 'full_body', 'Barbell'),
    ('Clean and Press', 'full_body', 'Barbell'),
    ('Power Clean', 'full_body', 'Barbell'),
    ('Snatch', 'full_body', 'Barbell'),
    ('Thruster', 'full_body', 'Barbell'),
    ('Burpee', 'full_body', 'Bodyweight'),
    ('Kettlebell Swing', 'full_body', 'Kettlebell'),
    ('Turkish Get-Up', 'full_body', 'Kettlebell'),

    -- Cardio
    ('Running', 'cardio', 'Bodyweight'),
    ('Treadmill Run', 'cardio', 'Machine'),
    ('Cycling', 'cardio', 'Machine'),
    ('Rowing Machine', 'cardio', 'Machine'),
    ('Elliptical', 'cardio', 'Machine'),
    ('Stair Climber', 'cardio', 'Machine'),
    ('Jump Rope', 'cardio', 'Other'),
    ('Incline Walk', 'cardio', 'Machine')
) as v(name, mg, eq)
where not exists (
    select 1 from exercises e where e.name = v.name and e.is_system = true
);
