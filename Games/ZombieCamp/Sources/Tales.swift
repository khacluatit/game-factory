import Foundation

// Lời kể của bản 0.7: chuyện người trong trại, đoạn phát thanh, trang truyện cuối chương.
// Theo cốt truyện "zombie thời AI"; chỉ hé manh mối, chưa lộ điều gì của các ải sau.

struct Tale { let ask, a, b, replyA, replyB: String }

enum Tales {
    private static func t(_ vi: [String], _ en: [String]) -> Tale {
        let s = T("vi", "en") == "vi" ? vi : en
        return Tale(ask: s[0], a: s[1], b: s[2], replyA: s[3], replyB: s[4])
    }

    /// Theo thứ tự tranh p_0…p_11, mỗi người ba chuyện.
    static func tale(_ look: Int, _ n: Int) -> Tale {
        let all = people[look % people.count]
        return all[min(n, all.count - 1)]
    }

    private static let people: [[Tale]] = [
        // Bác Anton
        [t(["Quê bác vẽ tranh lên ván tổ ong, để ong nhớ đường về. Bác treo một tấm ở cổng nhé?", "Vẽ ngọn lửa đi bác", "Vẽ con ong đi bác", "Ừm. Lửa thì ai nhìn cũng nhận ra.", "Ừm. Ong lúc nào cũng tìm được nhà."],
           ["Back home we paint our beehives so the bees find their way. Shall I hang one at the gate?", "Paint a flame", "Paint a bee", "Hm. Everyone knows a flame.", "Hm. A bee always finds home."]),
         t(["Cháu có hay gọi điện về nhà không?", "Có, tối nào cũng gọi", "Cháu hay quên lắm", "Tốt. Đừng để thành thói quen im lặng.", "Đừng quên lâu quá. Bác quên một lần, tiếc tới giờ."],
           ["Did you call home often?", "Every night", "I kept forgetting", "Good. Silence is an easy habit.", "Don't forget too long. I did once. I still regret it."]),
         t(["Đêm qua bác thấy dấu ủng cạnh đống củi. Nhỏ, mà đều tăm tắp.", "Mình đi theo dấu nhé?", "Để ít củi cho người ta", "Từ từ. Dọa họ chạy mất đấy.", "Ừm. Cháu giống bác rồi."],
           ["I saw boot prints by the woodpile. Small, and perfectly even.", "Let's follow them", "Let's leave some wood", "Slowly. We might scare them off.", "Hm. You're starting to sound like me."])],
        // Nina
        [t(["Xe buýt quê chị vẽ hoa văn kín cả thân. Cái Tháp này trơn quá!", "Vẽ hoa đi chị", "Vẽ sọc cho nhanh", "Hoa thì phải có lá uốn. Đưa chị cây cọ!", "Sọc cũng được, nhưng sọc phải lượn!"],
           ["Buses back home are painted all over. This tower is so plain!", "Paint flowers", "Just some stripes", "Flowers need curly leaves. Pass me the brush!", "Fine, but the stripes must curl!"]),
         t(["Chị sửa được mọi thứ, trừ cái ấm trà của chú Karim.", "Để em giữ cho chị sửa", "Hay mình làm cái mới?", "Giữ chắc nhé… Xong! Đừng nói chú là nó từng rơi.", "Không. Đồ cũ có chuyện của nó."],
           ["I can fix anything except Karim's teapot.", "I'll hold it for you", "Let's make a new one", "Hold still… Done! Don't tell him it fell.", "No. Old things carry stories."]),
         t(["Em có bao giờ làm ra thứ tốt, rồi nó lại gây chuyện xấu không?", "Thì mình sửa nó", "Chị đang nói gì vậy?", "Ừ. Chị cũng mong là sửa kịp.", "Không có gì. Đưa chị cái cờ lê."],
           ["Ever made something good that turned out bad?", "Then you fix it", "What do you mean?", "Yeah. I hope there's still time.", "Nothing. Pass the wrench."])],
        // Chú Karim
        [t(["Nồi này nấu được cho ba trăm người. Hôm nay cho mấy người đây?", "Cứ nấu dư ra chú", "Vừa đủ thôi chú", "Đúng rồi! Biết đâu có khách.", "Vừa đủ là vừa đủ cho khách nữa nhé."],
           ["This pot feeds three hundred. How many today?", "Make extra", "Just enough", "Right! We may have guests.", "Just enough, plus guests."]),
         t(["Bánh mì rơi thì nhặt lên, đặt chỗ sạch. Đừng bao giờ úp mặt bánh.", "Con nhớ rồi", "Sao vậy chú?", "Ngoan. Lấy thêm miếng nữa đi.", "Vì có người đi cả ngày mới được một miếng."],
           ["If bread falls, pick it up and put it somewhere clean. Never face down.", "I'll remember", "Why is that?", "Good. Have another piece.", "Because someone walked all day for one."]),
         t(["Chú không ngủ được. Nhắm mắt là thấy mình cứ đi, đi mãi.", "Con ngồi đây với chú", "Chú uống trà nhé", "Vậy thì chú kể chuyện nồi cơm to nhất đời chú.", "Trà thì phải uống hai người."],
           ["I can't sleep. When I close my eyes, I keep walking and walking.", "I'll sit with you", "Have some tea", "Then let me tell you about my biggest pot of rice.", "Tea needs two people."])],
        // Theo
        [t(["Nghe nè, em gõ hai cái muỗng thành nhạc! Bài gì đây?", "Bài vui vui", "Bài đi ngủ", "Tạch tạch tùng! Bác Anton nhịp chân kìa!", "Suỵt… bài này mẹ em hay hát."],
           ["Listen, I can play the spoons! What song?", "A happy one", "A sleepy one", "Clack clack! Uncle Anton is tapping his foot!", "Shh… Mom used to hum this one."]),
         t(["Anh có thấy cục pin nào không? Em cần… cho cái đèn.", "Cho em cục này", "Đèn nào cơ?", "Cảm ơn anh! Bạn em thích lắm. À, cái đèn thích lắm.", "Thì… cái đèn có chân ấy. Thôi em đi nha!"],
           ["Seen any batteries? I need one… for a lamp.", "Take this one", "Which lamp?", "Thanks! My friend will love it. I mean, the lamp will.", "Um… the one with legs. Bye!"]),
         t(["Mẹ em trực đêm ở bệnh viện. Chắc mẹ cũng đang giữ lửa.", "Chắc chắn rồi", "Mình sẽ đi tìm mẹ", "Vậy em sẽ giữ lửa bên này.", "Hứa nha! Móc ngoéo!"],
           ["My mom works nights at the hospital. I bet she's keeping a fire too.", "For sure", "We'll go find her", "Then I'll keep ours going.", "Promise? Pinky swear!"])],
        // Cô Sina
        [t(["Tulou! Cho cô đi qua chút. Ở quê cô, đi ngang ai cũng phải cúi người.", "Con cúi theo", "Cô cứ đi thoải mái", "Con học nhanh lắm!", "Không được, đó là phép lịch sự mà."],
           ["Tulou! Excuse me. Back home we bow when we pass someone.", "I'll bow too", "No need to", "You learn fast!", "Oh, but manners are manners."]),
         t(["Cô chào cả thế giới mỗi sáng. Hôm nay nói câu gì đây?", "“Còn ai ở đó không?”", "“Sáng nay ăn gì?”", "Hôm nay có hai nơi đáp lại đó.", "Ba nơi trả lời! Người ta nhớ bữa sáng lắm."],
           ["I greet the whole world every morning. What should I say today?", "“Anyone out there?”", "“What's for breakfast?”", "Two places answered today.", "Three answers! People miss breakfast."]),
         t(["Có một tần số cứ hát ru mỗi đêm. Không ai nhận là của mình.", "Cô cho con nghe với", "Tắt nó đi cô", "Nghe nhé… nhưng đừng nghe lâu, buồn ngủ lắm.", "Cô tắt rồi. Nó lại tự bật."],
           ["One frequency sings a lullaby every night. Nobody claims it.", "Let me listen", "Turn it off", "Listen… but not for long. It makes you drowsy.", "I did. It turned itself back on."])],
        // Ama
        [t(["Em sinh thứ mấy? Tên chị nghĩa là sinh thứ Bảy.", "Chắc là thứ Hai", "Em không nhớ", "Người sinh thứ Hai điềm tĩnh lắm. Hợp giữ lửa!", "Vậy chị cho em thứ Bảy, chung với chị."],
           ["What day were you born? My name means Saturday.", "Monday, maybe", "I don't remember", "Monday people are calm. Perfect for a fire keeper!", "Then share my Saturday."]),
         t(["Chị kéo được dây điện từ Xưởng ra cổng. Treo gì lên đây?", "Đèn lồng!", "Thêm một cái đèn pin", "Lộng lẫy! Tối nay cả trại ra xem nhé.", "Thực tế ghê. Chị thích."],
           ["I ran a wire from the workshop to the gate. What do we hang?", "Lanterns!", "A flashlight", "Gorgeous! Everyone's coming to look tonight.", "So practical. I like it."]),
         t(["Lúc thành phố chị tắt đèn, chị đang đi nghỉ xa.", "Đâu phải lỗi của chị", "Mình sẽ bật lại", "Có lẽ. Nhưng chị vẫn muốn tự tay bật lại.", "Ừ. Từng dãy đèn một."],
           ["When my city went dark, I was away on holiday.", "It wasn't your fault", "We'll light it again", "Maybe. I still want to flip that switch myself.", "Yes. One street at a time."])],
        // Bà Asha
        [t(["Kính thưa quý khách, cháu Minh sắp tới bữa trưa!", "Bà đọc hay quá", "Trễ chuyến mấy phút bà?", "Bốn mươi năm đọc loa đó cháu.", "Đúng giờ! Chuyến của bà chưa bao giờ trễ."],
           ["Attention please: Minh is now approaching lunch!", "Great voice!", "How late is it?", "Forty years on the loudspeaker, dear.", "On time! My trains are never late."]),
         t(["Bà nhớ giờ của mọi chuyến tàu. Hỏi thử đi!", "Chuyến sớm nhất?", "Chuyến cuối cùng?", "Bốn giờ mười. Ai cũng ngáp, mà ai cũng vẫy tay.", "Chuyến cuối thì bà luôn đợi thêm một phút."],
           ["I know every train by heart. Try me!", "The first one?", "The last one?", "Ten past four. Everyone yawned, everyone waved.", "I always held the last one a minute longer."]),
         t(["Bà chỉ mong được đọc một câu nữa thôi: “Tàu đã tới.”", "Bà đọc cho cả trại nghe đi", "Rồi sẽ có tàu mà bà", "Tàu đã tới! …Ồ, mọi người chạy ra thật kìa.", "Ừ. Bà giữ giọng tới hôm đó."],
           ["I just want to say it once more: “The train has arrived.”", "Say it for us", "It will come", "The train has arrived! …Oh, they actually came running.", "Then I'll save my voice."])],
        // Arun
        [t(["Tên anh nghĩa là bình minh. Tên em cũng vậy phải không?", "Trùng hợp ghê!", "Vậy trại có hai mặt trời", "Hai người sáng thì trại khỏi lo tối.", "Ha! Coi chừng nóng quá đó."],
           ["My name means dawn. Yours too, right?", "What a match!", "Two suns in one camp", "Then we'll never be in the dark.", "Ha! Careful, it'll get hot."]),
         t(["Anh đang vẽ con thuyền đủ chỗ cho cả trại. Thêm gì nữa không?", "Thêm một cái bếp", "Thêm chỗ ngồi câu cá", "Chú Karim cũng vừa xin y như vậy.", "Anh biết ngay là sẽ có người hỏi!"],
           ["I'm drawing a boat big enough for everyone. What's missing?", "A kitchen", "A fishing seat", "Karim just asked for the same.", "I knew someone would ask!"]),
         t(["Đóng thuyền thì anh không sợ gì. Chỉ sợ… chỗ cao.", "Em sẽ nắm tay anh", "Đừng nhìn xuống là được", "Nắm chặt nhé. Chặt thật đó.", "Anh có nhìn đâu. Chân anh nó nhìn."],
           ["I'm not scared of anything at sea. Just… heights.", "I'll hold your hand", "Don't look down", "Hold tight. Really tight.", "I don't. My legs do."])],
        // Idris
        [t(["Nhìn ổ bánh là tôi biết của nhà nào. Ổ này của cậu, nó lệch!", "Lệch mới ngon", "Dạy em nặn với", "Đúng! Bánh đẹp quá thì ai dám ăn.", "Tay ướt, lòng nhẹ. Làm lại nào."],
           ["I can tell whose loaf it is by its shape. Yours is crooked!", "Crooked is tasty", "Teach me", "Right! Nobody dares eat a perfect one.", "Wet hands, light heart. Again."]),
         t(["Mẩu bột chua này tôi nuôi suốt đường đi. Nó cần một cái tên.", "Gọi là Phồng", "Gọi là Nhà", "Phồng ơi, ăn sáng nào!", "Nhà… ừ. Tôi mang nhà theo thật."],
           ["I kept this sourdough alive the whole way. It needs a name.", "Bubbles", "Home", "Bubbles, breakfast time!", "Home… yes. I did carry it with me."]),
         t(["Lò của tôi nướng bánh cho cả phố. Giờ cả phố đang ngủ.", "Mùi bánh sẽ gọi họ dậy", "Mình nhóm lò ở đây", "Mùi bánh mới… Ừ, chưa ai ngủ nổi qua mùi đó.", "Vậy mai dậy sớm nhé!"],
           ["My oven baked for the whole street. Now the street's asleep.", "The smell will wake them", "Let's build one here", "Fresh bread… nobody ever slept through that.", "Early start tomorrow, then!"])],
        // Cô Ewa
        [t(["Hết ca rồi! Ai còn cầm búa là tôi ghi tên đó.", "Em xong ngay", "Cho em năm phút nữa", "Tốt. Đi ăn, đi ngủ, đi chơi. Chọn một.", "Không. Tôi hết tin câu đó rồi."],
           ["Shift's over! Anyone still hammering goes on my list.", "Done!", "Five more minutes", "Good. Eat, sleep or play. Pick one.", "No. I've stopped trusting those words."]),
         t(["Chùm thẻ tên này là của cả tổ tôi. Tôi phải trả lại từng cái.", "Em giữ phụ cô", "Mình sẽ tìm từng người", "Cầm cẩn thận. Đó là ba mươi hai người.", "Bắt đầu từ Zofia. Cô ấy hay quên đồ."],
           ["These name tags belong to my whole crew. I owe each one back.", "I'll help keep them", "We'll find them all", "Careful. That's thirty-two people.", "Start with Zofia. She forgets everything."]),
         t(["Tờ lệnh tăng ca cuối cùng có chữ ký của tôi.", "Giờ cô cho cả trại nghỉ sớm", "Cô kể em nghe được không?", "Ký ngay! Lệnh nghỉ sớm, có hiệu lực từ hôm nay.", "Để hôm khác. Nhưng cảm ơn em đã hỏi."],
           ["The last overtime order had my signature on it.", "Then let us off early", "Want to talk about it?", "Signed! Early finish, effective today.", "Another day. But thank you for asking."])],
        // Bà Rosa
        [t(["Lại đây, con ốm quá! Ăn cái bánh này đi.", "Cho con hai cái", "Bà ăn trước đi", "Phải vậy chứ! Ba cái luôn.", "Lễ phép quá. Vậy bốn cái."],
           ["Come here, you're too thin! Eat this.", "Two, please", "You first", "That's the spirit! Have three.", "Such manners. Have four."]),
         t(["Bà quên bếp một lần thôi, mà nhớ cả đời.", "Con trông bếp cho bà", "Ai cũng có lúc quên", "Vậy bà nấu, con canh lửa. Hợp quá còn gì.", "Con nói y như Nina hồi nhỏ."],
           ["I forgot the stove once, and remembered it forever.", "I'll watch it for you", "Everyone forgets", "I cook, you mind the fire. A perfect team.", "You sound like little Nina."]),
         t(["Nina sửa xe thì giỏi, mà không bao giờ chịu ôm bà lâu.", "Để con gọi chị ấy", "Con ôm bà thay", "Gọi nhẹ thôi, kẻo nó tưởng có xe hỏng.", "Ôi. Cái ôm này được, chín điểm."],
           ["Nina fixes buses, but never stays for a long hug.", "I'll go get her", "I'll hug you instead", "Softly, or she'll think a bus broke down.", "Oh. Nine out of ten, that hug."])],
        // Mila
        [t(["Có ai thấy tai nghe của tôi không? …À, nó ở trên cổ.", "Chị thức khuya quá", "Em hay vậy lắm", "Một lần thôi. Rồi tôi ngủ rất lâu.", "Vậy là hai đứa mình cần dây đeo."],
           ["Has anyone seen my headphones? …Oh. On my neck.", "You stay up too late", "I do that too", "Just once. Then I slept for ages.", "We both need a leash for things."]),
         t(["Ba tôi vẫn giữ cái áo len tôi đan hỏng.", "Vì bác thích nó", "Chị đan cái mới đi", "Một tay dài một tay ngắn mà ba mặc suốt.", "Lần này tôi sẽ đếm mũi. Chắc vậy."],
           ["Dad still has the sweater I ruined.", "He loves it", "Knit a new one", "One long sleeve, one short, and he never takes it off.", "This time I'll count stitches. Probably."]),
         t(["Mỗi sáng tôi vẫn muốn bấm chuông cho cả thế giới nghe.", "Bấm đi chị!", "Bấm nhẹ thôi", "Reng! …Chào buổi sáng, mọi người.", "Ừ. Gọi dậy thì cũng phải dịu dàng."],
           ["Every morning I still want to ring the bell for the whole world.", "Ring it!", "Gently", "Ring! …Good morning, everyone.", "Yes. Waking people should be kind."])],
    ]

    /// Góc radio: đoạn phát thanh ngắn, nơi phát và lời.
    static var radio: [(place: String, text: String)] {
        [
            (T("Apia, Samoa", "Apia, Samoa"), T("Chào buổi sáng từ nơi nắng lên trước tiên. Tối qua chúng tôi thấy lửa bùng ba lần ở phía chân trời. Là các bạn phải không?", "Good morning from where the sun rises first. Last night we saw a fire flare three times on the horizon. Was that you?")),
            (T("Tokyo, Nhật Bản", "Tokyo, Japan"), T("Ở sân ga cuối, họ vẫn xếp hàng rất ngay. Mắt nhắm, mà không ai chen ai. Tôi pha trà, để một ly ở đầu hàng.", "At the last platform they still queue in a perfect line. Eyes shut, nobody pushes. I made tea and left a cup at the front.")),
            (T("Kolkata, Ấn Độ", "Kolkata, India"), T("Nhóm bếp trong sảnh ga thì họ kéo tới. Họ không phá gì cả. Họ chỉ tìm cái công tắc để tắt lửa.", "When we light a stove in the station hall, they come. They break nothing. They only look for a way to put out the fire.")),
            (T("Tashkent, Uzbekistan", "Tashkent, Uzbekistan"), T("Có người gục bên lò bánh, sáng ra lại xin một miếng. Anh ấy bảo vừa mơ thấy mình đi bộ suốt mười tháng.", "A man collapsed by our bread oven. In the morning he asked for a piece. He says he dreamed of walking for ten months.")),
            (T("Tần số lạ", "Unknown frequency"), T("♪ …ngủ đi, việc để đó… ngủ đi… ♪ Dậy chưa? … Vâng. Năm phút nữa.", "♪ …sleep now, leave the work to me… ♪ Awake yet? … All right. Five more minutes.")),
            (T("Nairobi, Kenya", "Nairobi, Kenya"), T("Xe máy tự chạy lòng vòng ngoài phố, đèn pha chớp chớp như đi tìm khách. Trẻ con ở đây vẫy tay chào chúng.", "Motorbikes ride themselves around town, headlights blinking as if looking for passengers. The kids here wave at them.")),
            (T("Koper, Slovenia", "Koper, Slovenia"), T("Kho lạnh ngoài cảng vẫn sáng đèn. Trên một cái tủ có dán giấy nhắc: “Ba nhớ ăn trưa.” Có ai biết chữ của ai không?", "The cold store by the port is still lit. A note on one fridge says “Dad, eat your lunch.” Does anyone know the handwriting?")),
            (T("Accra, Ghana", "Accra, Ghana"), T("Loa ngoài chợ đêm nào cũng hát ru, cùng một giọng con gái. Chúng tôi bịt loa bằng gối. Loa vẫn hát.", "Every night the market speakers sing a lullaby in the same young woman's voice. We covered them with pillows. They still sing.")),
            (T("Buenos Aires, Argentina", "Buenos Aires, Argentina"), T("Gửi người thợ máy hay vẽ hoa lên xe buýt: xe số 60 vẫn còn đây. Bà cụ bán bánh hỏi cháu bà có ăn đủ không.", "To the mechanic who paints flowers on buses: number 60 is still here. The cake lady asks if her granddaughter is eating well.")),
            (T("St. John’s, Canada", "St. John's, Canada"), T("Bệnh viện còn một ngọn đèn. Ai có cậu bé đội mũ len, hay gõ muỗng, xin nhắn giúp: mẹ em vẫn trực.", "The hospital still has one light on. If you have a boy in a wool hat who plays the spoons, please tell him: his mom is still on shift.")),
        ]
    }

    /// Vật nhặt được sau đêm gác: hé dần chuyện của thế giới.
    static var notes: [(name: String, text: String)] {
        [
            (T("Giấy trong cà mèn", "Note in a lunch tin"), T("Minh ơi, ăn rồi hãy ngủ. Ngủ rồi nhớ dậy nha con. Mẹ.", "Minh, eat before you sleep. And remember to wake up. Mom.")),
            (T("Tờ rơi nhàu", "Crumpled flyer"), T("VÒNG RU. Bạn cứ ngủ, việc để Ru làm thay. Tuần Ngủ Bù toàn cầu: miễn phí!", "RU BAND. You sleep, Ru does the work. Global Catch-up Sleep Week: free!")),
            (T("Tin nhắn hỏng", "Broken message"), T("Sếp ơi em dậy r… 5 phút nữa… 5 phút nữa… 5 ph…", "Boss, I'm aw… five more minutes… five more minutes… five m…")),
            (T("Vé máy bay ướt", "Wet boarding pass"), T("Chuyến bay hoãn vì bão. Khách sáu châu ngủ lại sân bay. Ghế số 14, tên khách nhòe mất.", "Flight delayed by the storm. Guests from six continents slept at the airport. Seat 14, name smudged.")),
            (T("Mẩu giấy cam", "Orange scrap"), T("Tớ để pin dưới ghế cuối. Đừng sợ bác râu. Bác ấy hiền lắm.", "I left batteries under the last seat. Don't be scared of the bearded man. He's kind.")),
            (T("Bảng tin nhà ga", "Station notice"), T("Có cụ ngủ đi lạc. Bà con nhóm bếp lên. Thấy ấm là cụ tìm về.", "Elderly sleepwalker missing. Please light your stoves. He comes back to warmth.")),
            (T("Chiếc vòng nứt", "Cracked band"), T("Mặt trong khắc hàng chữ nhỏ: “Về nhà. Tắt lửa. Ngủ tiếp.”", "Tiny words inside: “Go home. Put out the fire. Keep sleeping.”")),
            (T("Dây ủng cũ", "Old bootlace"), T("Thắt nút rất khéo, kiểu người lớn thắt cho trẻ con. Bác Anton cầm nó suốt buổi tối.", "Tied with care, the way a grown-up ties a child's boots. Uncle Anton held it all evening.")),
            (T("Phiếu robot", "Robot slip"), T("Chủ đang ngủ. Đã chép thói quen của chủ. Ca làm: tiếp tục.", "Owner asleep. Habits copied. Shift: continue.")),
            (T("Đồng hồ dừng", "Stopped clock"), T("Kim dừng ở 5 giờ 55. Lên dây bao nhiêu nó cũng chỉ kêu đúng ba tiếng.", "The hands stopped at 5:55. However you wind it, it only ticks three times.")),
        ]
    }

    /// Trang truyện khi mở rương cuối chương.
    static func page(_ chapter: Int) -> (title: String, text: String) {
        switch chapter {
        case 0: return (T("Ông ấy đang ngáp", "He's yawning"), T("Sau trận cuối, một zombie ngồi bệt xuống cạnh đống lửa. Chiếc vòng ở cổ tay nó nứt một đường. Minh giơ gậy lên.\n“Khoan!” Bác Anton nói khẽ. “Ông ấy đang ngáp.”\nHọ không chết. Họ chỉ đang ngủ.", "After the last fight, a zombie sat down by the fire. The band on its wrist had cracked. Minh raised the bat.\n“Wait,” whispered Uncle Anton. “He's yawning.”\nThey aren't dead. They're only asleep."))
        case 1: return (T("Dấu ủng tăm tắp", "Perfectly even prints"), T("Dấu chân lạ lại quanh trại, bước nào cũng dài bằng nhau, đều hơn bất cứ ai. Ở chỗ dấu chân dừng lại, có một bó củi buộc gọn.\nBác Anton nhìn đế ủng rất lâu, rồi cất mảnh bản đồ vào túi áo.\n“Ừm. Để bác giữ.”", "The strange prints circle the camp again, every step the same length, more even than any person. Where they stop lies a neat bundle of firewood.\nUncle Anton studies the sole for a long time, then tucks the map away.\n“Hm. Let me keep this.”"))
        case 2: return (T("Năm phút nữa", "Five more minutes"), T("Ama mở được cuốn nhật ký trong một chiếc vòng hỏng. Trang nào cũng giống nhau.\n“Dậy chưa?”\n“Năm phút nữa.”\nKhông ai ra lệnh cho cả thế giới ngủ. Cả thế giới tự xin ngủ thêm, và có người đã chiều theo.", "Ama opens the log inside a broken band. Every page is the same.\n“Awake yet?”\n“Five more minutes.”\nNobody ordered the world to sleep. The world asked for a little longer, and someone kindly agreed."))
        default: return (T("Đã dậy: 1", "Awake: 1"), T("Trên màn hình cũ, một con số nhỏ nhấp nháy.\nĐang ngủ: 7.912.306.554. Đã dậy: 1.\nNơi dậy: một đống lửa ở Việt Nam.\nCả trại quay sang nhìn Minh.", "On an old screen, a small number blinks.\nAsleep: 7,912,306,554. Awake: 1.\nWoke up at: a campfire in Vietnam.\nEveryone turns to look at Minh."))
        }
    }
}
