clear all
close all
clc

%% Step 1: Load Model and Image
disp('--- Step 1: Loading Model and Image ---');
netFile = 'WoundSegmentation_UNet.mat';
if ~exist(netFile, 'file'), error('Network file not found.'); end
load(netFile, 'net');
disp('U-Net model loaded.');

imagePath = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-segmentation-master\data\Foot Ulcer Segmentation Challenge\test\images\1011.png';
if ~exist(imagePath, 'file'), error('Image file not found.'); end
testImage = imread(imagePath);
disp('Image ''1011.png'' loaded.');

%% Step 2: Segment Image
disp('--- Step 2: Segmenting Image ---');
L_pred_categorical = semanticseg(testImage, net);
predictedMask = (L_pred_categorical == "wound");

if sum(predictedMask(:)) == 0
    warning('No wound detected. Halting script.');
    figure; imshow(testImage); title('No Wound Detected');
    return;
end
disp('Wound detected.');

%% Step 3: Extract Path
disp('--- Step 3: Extracting Path ---');
cleanedMask = bwareaopen(predictedMask, 50);
filledMask = imfill(cleanedMask, 'holes');
boundaries = bwboundaries(filledMask, 'noholes');
woundBoundary = boundaries{1};
simplificationFactor = 25;
simpleBoundary = woundBoundary(1:simplificationFactor:end, :);
disp(['Path simplified to ', num2str(size(simpleBoundary,1)), ' points.']);

%% Step 4: Calibrate Coordinates ⚠️
disp('--- Step 4: Calibrating Coordinates ---');
% =======================================================================
% CRITICAL: VERIFY THESE CALIBRATION VALUES FOR YOUR SETUP!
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
disp('Coordinates converted to millimeters.');

%% Step 5: Generate G-code File
disp('--- Step 5: Generating G-code File ---');
safe_Z_height = 5.0;
work_Z_height = 0.5;
feed_rate = 1500;

outputDir = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-gcode';
if ~exist(outputDir, 'dir'), mkdir(outputDir); end
filename = 'gcode_from_1011.gcode';
gcode_filepath = fullfile(outputDir, filename);

fileID = fopen(gcode_filepath, 'w');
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
disp(['G-code saved to: ', gcode_filepath]);

%% Step 6: Visualize G-code Trajectory (Backplotting)
disp('--- Step 6: Visualizing G-code Path ---');
visualizeGCode(gcode_filepath); % Call the visualization function

%% --------------------- HELPER FUNCTION ---------------------
function visualizeGCode(filepath)
    % Reads a G-code file and plots its 3D trajectory.

    if ~exist(filepath, 'file')
        error('G-code file not found for visualization.');
    end

    file_content = fileread(filepath);
    lines = strsplit(file_content, '\n');

    % Initialize storage for coordinates and current position
    path_points = [];
    current_pos = [0, 0, 0]; % Start at home [X, Y, Z]

    figure('Name', 'G-code Trajectory Visualization', 'WindowState', 'maximized');
    hold on;
    grid on;
    axis equal;
    title('3D Robot Trajectory Preview');
    xlabel('X (mm)');
    ylabel('Y (mm)');
    zlabel('Z (mm)');
    view(30, 30); % Set 3D viewing angle

    for i = 1:length(lines)
        line = strtrim(lines{i});
        if isempty(line) || startsWith(line, '(') || ~startsWith(line, {'G0', 'G1'})
            continue; % Skip comments, empty lines, and non-movement commands
        end
        
        % Parse X, Y, Z values from the line
        new_pos = current_pos;
        x_val = regexp(line, 'X([\-]*\d+\.?\d*)', 'tokens');
        y_val = regexp(line, 'Y([\-]*\d+\.?\d*)', 'tokens');
        z_val = regexp(line, 'Z([\-]*\d+\.?\d*)', 'tokens');

        if ~isempty(x_val), new_pos(1) = str2double(x_val{1}{1}); end
        if ~isempty(y_val), new_pos(2) = str2double(y_val{1}{1}); end
        if ~isempty(z_val), new_pos(3) = str2double(z_val{1}{1}); end

        % Determine movement type and plot
        if contains(line, 'G0') % Rapid Move
            plot3([current_pos(1), new_pos(1)], [current_pos(2), new_pos(2)], [current_pos(3), new_pos(3)], 'r--', 'LineWidth', 1.5);
        elseif contains(line, 'G1') % Linear (Work) Move
            plot3([current_pos(1), new_pos(1)], [current_pos(2), new_pos(2)], [current_pos(3), new_pos(3)], 'b-', 'LineWidth', 2);
        end
        
        current_pos = new_pos;
    end
    
    % Add a legend
    legend({'G0 (Rapid Move)', 'G1 (Work Move)'});
    hold off;
    disp('Trajectory visualization complete.');
end