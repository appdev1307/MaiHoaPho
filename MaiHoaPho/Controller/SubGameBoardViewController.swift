//
//  SubGameBoardViewController.swift
//  MaiHoaPho
//
//  Created by ngoctam on 8/31/18.
//  Copyright © 2018 ngoctam. All rights reserved.
//

import UIKit
import AVFoundation

class SubGameBoardViewController: UIViewController {
    
    var audioPlayer: AVAudioPlayer?
    
    let GridX = 0
    let GridY = 29
    
    let CellHight = 35
    let CellWidth = 35
    
    var GridXstart:Double = 00.00
    var GridYStart:Double = 00.00
    
    // Background layer
    var bckground = CALayer()
    
    var boardlayer = CALayer()
    
    // Board + grid live inside this container. Only the container is moved,
    // so pieces always keep the same position relative to the board.
    var boardContainer = CALayer()
    
    // Fixed top margin of the board inside the game board view (points)
    let BoardTopMargin: CGFloat = 0
    
    // Game grid to store chess pieces
    var gamegrid: GameGrid? = nil
    
    // Title of mai hoa pho to display
    
    // It indicates that the first initialization has been done
    var bfirstinit = false
    
    func getlayer() -> CALayer{
        return self.view.layer
    }
    
    func gotoPrev(){
        if gamegrid != nil{
            gamegrid?.goPrevious()
        }
    }
    
    func gotoNext(){
        if gamegrid != nil{
            gamegrid?.gotoNext1()
        }
    }
    
    
    func doReset(){
        bfirstinit = false
        
        // Do resource clearance from grid
        gamegrid?.doReset()
        
        // remove all calayer
        boardlayer.removeFromSuperlayer()
        gamegrid?.removeFromSuperlayer()
        
        // Initialization again
        doFirstInit()
    }
    
    func doFirstInit(){
        
        if bfirstinit == false {
            let boardimage = UIImage(named: "WOOD.png")
            let boardSize  = boardimage?.size ?? CGSize(width: 320, height: 354)
            
            // No animation while (re)building the board
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            
            // Board and grid are positioned relative to the container (always 0,0 based)
            boardlayer.frame = CGRect(origin: .zero, size: boardSize)
            boardlayer.contents = boardimage?.cgImage
            boardlayer.contentsGravity = CALayerContentsGravity.center
            
            // Initialize game grid for setting chess pieces
            gamegrid = GameGrid()
            
            gamegrid?.chessHandlerInit(FileName: GameTitleList.getFileName())
            
            // Anchor point of the grid - fixed, no dependency on view size
            gamegrid?.doInit(X: GridX, y: GridY, cellheight: CellHight, cellwidth: CellWidth)
            
            boardContainer.frame = CGRect(origin: boardOrigin(boardSize: boardSize), size: boardSize)
            boardContainer.addSublayer(boardlayer)
            boardContainer.addSublayer(gamegrid!)
            
            if boardContainer.superlayer == nil {
                getlayer().addSublayer(boardContainer)
            }
            
            CATransaction.commit()
            
            bfirstinit = true
        }
        else{
            // Do nothing
        }
    }
    
    // Horizontal: centered. Vertical: fixed top margin.
    // Computed from the CURRENT view size; re-applied in viewDidLayoutSubviews
    // because doFirstInit() is first called from prepare(for:segue:), before Auto Layout
    // has given this view its real size (it still has the storyboard size 320x410 then).
    private func boardOrigin(boardSize: CGSize) -> CGPoint {
        let x = max(0, (self.view.bounds.width - boardSize.width) / 2)
        return CGPoint(x: x.rounded(), y: BoardTopMargin)
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        guard bfirstinit else { return }
        
        let newOrigin = boardOrigin(boardSize: boardContainer.bounds.size)
        if boardContainer.frame.origin != newOrigin {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            boardContainer.frame.origin = newOrigin
            CATransaction.commit()
        }
    }
    
    func doPlayMusic() {
        if GameSetting.AudioOn {
            do {
                if let fileURL = Bundle.main.path(forResource: GameSetting.FileName[GameSetting.FileIndexSelected], ofType: "mp3") {
                    audioPlayer = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: fileURL))
                    
                    if GameSetting.MusicRepeat {
                        audioPlayer?.numberOfLoops = -1
                    }
                    else{
                        audioPlayer?.numberOfLoops = 0   // 0 = play once (1 would play twice)
                    }
                    audioPlayer?.prepareToPlay()
                    audioPlayer?.play()
                } else {
                    print("No file with specified name exists")
                }
            } catch let error {
                print("Can't play the audio file failed with an error \(error.localizedDescription)")
            }
        }
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Do any additional setup after loading the view.
        self.view.clipsToBounds = true
        
        let image = UIImage(named: "coffee.jpg")
        bckground.contents = image?.cgImage
        bckground.contentsGravity = CALayerContentsGravity.center
        getlayer().addSublayer(bckground)
        
        // Music
        doPlayMusic()
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }
    
    
    /*
     // MARK: - Navigation
     
     // In a storyboard-based application, you will often want to do a little preparation before navigation
     override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
     // Get the new view controller using segue.destinationViewController.
     // Pass the selected object to the new view controller.
     }
     */
}
