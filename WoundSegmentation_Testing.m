% --- Start of a new script: test_unet.m ---
clear all
close all
clc

% Load the trained network
load('WoundSegmentation_UNet.mat', 'net');

% Define the paths to your test data
dataDir = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-segmentation-master\data';
testImagePaths = fullfile(dataDir, 'Foot Ulcer Segmentation Challenge', 'test', 'images');

% Define class names (must match your training setup)
classNames = ["background", "wound"];

% Create the image datastore for the test images.
imdsTest = imageDatastore(testImagePaths, 'FileExtensions', '.png', 'IncludeSubfolders', true);
disp('Test datastore loaded.');

% --- 1. Run Predictions and Save Results ---
% Create a directory to store the test prediction results
outputDir = 'test_predictions';
if ~exist(outputDir, 'dir')
    mkdir(outputDir)
end

% Use semanticseg to predict segmentation on the test images.
% The results are saved as image files in 'outputDir'.
disp('Running predictions on the test set...');
pxdsResults = semanticseg(imdsTest, net, ...
    'MiniBatchSize', 8, ...        % Adjust if you run out of memory
    'WriteLocation', outputDir, ...
    'Verbose', false);
disp(['Predictions saved in the ''', outputDir, ''' folder.']);


% --- 2. Visualize a Few Test Results ---
disp('Displaying visual results for a few test images...');
figure('Name', 'Test Set Predictions', 'NumberTitle', 'off', 'WindowState', 'maximized');

% Loop to display the first 4 images from the test set
num_examples_to_show = min(4, numel(imdsTest.Files)); % Show up to 4 images
for i = 1:num_examples_to_show
    % Read the original image and its corresponding prediction
    I = readimage(imdsTest, i);
    L_pred_categorical = readimage(pxdsResults, i);

    % Create an overlay image to visualize the prediction
    % We use yellow for the predicted wound
    overlay_pred = labeloverlay(I, L_pred_categorical, 'Colormap', [0 0 0; 1 1 0], 'Transparency', 0.4);

    % Display in a subplot
    subplot(num_examples_to_show, 2, (i-1)*2 + 1);
    imshow(I);
    if i==1, title('Original Test Image'), end;

    subplot(num_examples_to_show, 2, (i-1)*2 + 2);
    imshow(overlay_pred);
    if i==1, title('Predicted Segmentation'), end;
end