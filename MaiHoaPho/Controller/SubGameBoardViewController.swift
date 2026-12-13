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
    
    // Fine-tune after centering (points). Negative = move up, positive = move down.
    let BoardVerticalOffset: CGFloat = 0
    
    // Minimum free space between the board and the edges of the game board view (points)
    let BoardSidePadding: CGFloat = 8
    
    // Upper limit for scaling up. Board/piece images are 1x bitmaps,
    // too much scaling makes them blurry.
    let MaxBoardScale: CGFloat = 1.6
    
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
            
            // Size = original board size; scaling + centering is done in layoutBoard()
            boardContainer.bounds = CGRect(origin: .zero, size: boardSize)
            layoutBoard()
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
    
    // Board is scaled to fit the game board view (aspect ratio kept) and centered
    // both horizontally and vertically. The whole container (board + grid + pieces)
    // is scaled with one transform, so GameGrid's cell/offset math stays unchanged.
    // Re-applied in viewDidLayoutSubviews because doFirstInit() is first called from
    // prepare(for:segue:), before Auto Layout has given this view its real size
    // (it still has the storyboard size 320x410 then).
    private func layoutBoard() {
        let boardSize = boardContainer.bounds.size
        let area      = self.view.bounds
        guard boardSize.width > 0, boardSize.height > 0, area.width > 0, area.height > 0 else { return }
        
        let availW = area.width  - 2 * BoardSidePadding
        let availH = area.height - 2 * BoardSidePadding
        var scale  = min(availW / boardSize.width, availH / boardSize.height)
        scale      = min(max(scale, 0.5), MaxBoardScale)
        
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // anchorPoint is (0.5, 0.5) -> position is the center of the board
        boardContainer.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        boardContainer.position = CGPoint(x: area.midX.rounded(),
                                          y: (area.midY + BoardVerticalOffset).rounded())
        CATransaction.commit()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        guard bfirstinit else { return }
        layoutBoard()
    }
    
    // Apply music settings changed in the Settings screen
    // restart = true : audio switched on/off or another song selected
    // restart = false: only the repeat mode changed -> keep playing, update loops
    func applyMusicSettings(restart: Bool) {
        if !GameSetting.AudioOn {
            audioPlayer?.stop()
            audioPlayer = nil
            return
        }
        
        if restart || audioPlayer == nil {
            audioPlayer?.stop()
            audioPlayer = nil
            doPlayMusic()
        }
        else if let player = audioPlayer {
            player.numberOfLoops = GameSetting.MusicRepeat ? -1 : 0
            if GameSetting.MusicRepeat && !player.isPlaying {
                // Song had already finished (repeat was off) -> start again
                player.play()
            }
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
