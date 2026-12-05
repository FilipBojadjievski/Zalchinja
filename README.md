WIMID (Wrist IMU Meals and Intakes Dataset) is a dataset of wrist-worn inertial measurement unit (IMU) signals collected in free-living conditions during eating and non-eating activities. The dataset contains triaxial accelerometer and gyroscope measurements acquired from a smartwatch worn on the dominant hand, together with annotations related to meal occurrence, dietary intakes, and intake type. 

Version: 1.0
Release date: 2026-01-14

The data were collected from 11 participants during their everyday lives and comprise approximately 528 hours of recordings, including 159 meals. For 75 meals, participants additionally reported the number of dietary intakes, enabling both intake-level and meal-level analysis. In this dataset, a dietary intake corresponds to a wrist gesture consisting of moving the hand toward the mouth, inserting food, and then moving the hand back. Intakes may be performed directly by hand or using a fork, spoon, or chopsticks. Liquid consumption is not regarded as eating.

The smartwatch was configured to record IMU data at a nominal sampling frequency of 100 Hz. However, the recordings were not always acquired at exactly this frequency.
For this reason, the recordings of each accelerometer and gyroscope axis were linearly interpolated to a fixed sampling frequency of 100 Hz. Subsequently, a median filter with a window size of 5 samples was applied to each axis in order to smooth the signals. The dataset provides IMU data preprocessed as described above.

WIMID builds on data collected and analyzed in earlier work. The dataset has since been extended, reorganized, and supplemented with updated documentation.

The data were collected by researchers at the Department of Intelligent Systems, Jožef Stefan Institute.

The WIMID dataset has the following structure:

```text
WIMID/
├── README.md
├── LICENSE.txt
└── data/
    ├── smartwatch_measurements/
    │   ├── P01/
    │   │   ├── <subject-specific IMU CSV files>
    │   │   └── ...
    │   ├── P02/
    │   │   ├── <subject-specific IMU CSV files>
    │   │   └── ...
    │   └── ...
    └── food_diary/
        └── food_diary.csv
```


Data description

Smartwatch IMU Measurements

IMU data are provided as CSV files organized by participant under:

data/smartwatch_measurements/PXX/

Each participant folder (P01, P02, …) contains CSV files with IMU measurements collected using a smartwatch.

CSV Columns (IMU files)

Timestamp
Timestamp in milliseconds.

Acc_x, Acc_y, Acc_z
Triaxial accelerometer measurements expressed in gravitational units (g).

Gyro_x, Gyro_y, Gyro_z
Triaxial gyroscope angular velocity measurements expressed in degrees per second (deg/s).

Label
Binary indicator of eating activity:
1 – participant is eating
0 – participant is not eating

Timestamps are expressed in milliseconds and are aligned across accelerometer, gyroscope, and label signals.


Food Diary

Food diary information is provided in:

data/food_diary/food_diary.csv

This file contains self-reported meal and intake information for all participants.

CSV Columns (food_diary.csv)

Subjects
Participant identifier (P01, P02, …). Identifiers correspond directly to folder names in smartwatch_measurements.

Meal_start
Start time of a meal in milliseconds.

Meal_end
End time of a meal in milliseconds.

Intake_count
Count of dietary intakes associated with the meal. If the subject did not count the intakes, the value is recorded as "/".

Intake_type
Type of dietary intake performed during the meal.
H – Hand
F – Fork
S – Spoon
Chopsticks – Chopsticks

Combined notation (e.g. H-F) indicates that multiple intake types occurred during the meal.
Use of a knife is omitted, since dietary intakes were not performed with a knife.

Relationship Between IMU Labels and Food Diary

Participant identifiers (P01, P02, …) are consistent across IMU measurements and the food diary.
Meal_start and Meal_end timestamps correspond to eating periods indicated by the Label column in IMU CSV files.
Eating activity can thus be identified either directly from the Label column in IMU data or indirectly from meal intervals provided in food_diary.csv.


Related publications:

- Stankoski, S., Jordan, M., Gjoreski, H., and Luštrek, M.
  “Smartwatch-Based Eating Detection: Data Selection for Machine Learning from Imbalanced Data with Imperfect Labels.”
  Sensors, 2021

If you use this dataset in academic work, please cite the WIMID dataset via its Zenodo record and acknowledge the related publication listed above.

License

This dataset is released under the Creative Commons Attribution 4.0 International (CC BY 4.0) license.
See LICENSE.txt for full terms.