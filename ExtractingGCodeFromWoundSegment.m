clear all
close all
clc

%% Step 1: Load the Trained Model and the Specific Image
disp('--- Step 1: Loading Model and Image ---');

netFile = 'WoundSegmentation_UNet.mat';
if ~exist(netFile, 'file'), error('The network file %s was not found.', netFile); end
load(netFile, 'net');
disp('U-Net model loaded successfully.');

imagePath = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-segmentation-master\data\Foot Ulcer Segmentation Challenge\test\images\1011.png';
if ~exist(imagePath, 'file'), error('The image file %s was not found.', imagePath); end
testImage = imread(imagePath);
disp(['Image ''1011.png'' loaded successfully.']);

%% Step 2: Run Segmentation to Get the Wound Mask
disp('--- Step 2: Segmenting Image to Find Wound ---');
L_pred_categorical = semanticseg(testImage, net);
predictedMask = (L_pred_categorical == "wound");

if sum(predictedMask(:)) == 0
    warning('No wound was detected in the image. Cannot generate G-code.');
    figure; imshow(testImage); title('No Wound Detected in Image 1011.png');
    return;
end
disp('Wound detected successfully.');

%% Step 3: Clean Mask and Extract Boundary
disp('--- Step 3: Processing Mask and Extracting Path ---');
cleanedMask = bwareaopen(predictedMask, 50);
filledMask = imfill(cleanedMask, 'holes');
boundaries = bwboundaries(filledMask, 'noholes');
woundBoundary = boundaries{1};
simplificationFactor = 25;
simpleBoundary = woundBoundary(1:simplificationFactor:end, :);
disp(['Path extracted and simplified to ', num2str(size(simpleBoundary,1)), ' points.']);

%% Step 4: CALIBRATE - Convert Pixels to Millimeters ⚠️
disp('--- Step 4: Calibrating and Converting Coordinates ---');
% =======================================================================
% CRITICAL: YOU MUST CHANGE THESE VALUES BASED ON YOUR PHYSICAL SETUP!
mm_per_pixel = 0.25;         % 🚨 EXAMPLE VALUE!
origin_offset_mm = [50, 50]; % 🚨 EXAMPLE VALUE!
% =======================================================================
robot_path_mm = zeros(size(simpleBoundary, 1), 2);
for i = 1:size(simpleBoundary, 1)
    pixel_row = simpleBoundary(i, 1);
    pixel_col = simpleBoundary(i, 2);
    robot_x = (pixel_col * mm_per_pixel) + origin_offset_mm(1);
    robot_y = (pixel_row * mm_per_pixel) + origin_offset_mm(2);
    robot_path_mm(i, :) = [robot_x, robot_y];
end
disp('Coordinates converted to millimeters based on your settings.');

%% Step 5: Generate the G-code File 🤖
disp('--- Step 5: Generating G-code File ---');
safe_Z_height = 5.0;
work_Z_height = 0.5;
feed_rate = 1500;

% --- MODIFIED SECTION ---
% Define the output directory
outputDir = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-gcode';

% Create the directory if it doesn't exist
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
    disp(['Folder created: ', outputDir]);
end

% Construct the full path for the G-code file
filename = 'gcode_from_1011.gcode';
gcode_filepath = fullfile(outputDir, filename);

% Open the file at the new location for writing
fileID = fopen(gcode_filepath, 'w');
% --- END MODIFIED SECTION ---

fprintf(fileID, 'G21 ; Set units to millimeters\n');
fprintf(fileID, 'G90 ; Use absolute positioning\n');
fprintf(fileID, 'G1 F%d ; Set feed rate\n\n', feed_rate);
fprintf(fileID, '(Generated from image: 1011.png)\n\n');
fprintf(fileID, 'G0 Z%.2f ; Lift tool\n', safe_Z_height);
start_point = robot_path_mm(1, :);
fprintf(fileID, 'G0 X%.2f Y%.2f ; Rapid move to start\n', start_point(1), start_point(2));
fprintf(fileID, 'G1 Z%.2f ; Lower tool\n', work_Z_height);
for i = 2:size(robot_path_mm, 1)
    next_point = robot_path_mm(i, :);
    fprintf(fileID, 'G1 X%.2f Y%.2f\n', next_point(1), next_point(2));
end
fprintf(fileID, 'G1 X%.2f Y%.2f ; Close loop\n', start_point(1), start_point(2));
fprintf(fileID, 'G0 Z%.2f ; Lift tool\n', safe_Z_height);
fprintf(fileID, 'G0 X0 Y0 ; Return to home\n');
fprintf(fileID, 'M2 ; End of program\n');
fclose(fileID);

disp('--- All Done! ---');
disp(['G-code saved to: ', gcode_filepath]); % Updated display message

%% Step 6: Final Visualization
figure('Name', 'G-code Generation from 1011.png', 'WindowState', 'maximized');
tiledlayout(1, 3);
nexttile; imshow(testImage); title('1. Original Test Image');
nexttile; imshow(predictedMask); title('2. Predicted Wound Mask');
nexttile; imshow(filledMask); hold on;
plot(simpleBoundary(:,2), simpleBoundary(:,1), 'r.-', 'MarkerSize', 15, 'LineWidth', 2);
title('3. Final Simplified Path');
hold off;